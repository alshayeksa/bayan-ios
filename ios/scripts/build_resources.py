"""Rebuilds ios/Bayan/Resources from the repository's source data.

Usage (from anywhere):  python ios/scripts/build_resources.py

Produces
  Data/content.db        read-only SQLite: verses, page layouts, tafsir, translation,
                         asbab al-nuzul, similar verses, hizb labels
  Data/surah-frame.txt   the ornamental surah header outline (SVG path data)
  PageFonts/pN.ttf       the 604 QCF V2 page fonts
  Fonts/                 Tajawal, Amiri Quran and the surah-name font

Long texts are stored as raw DEFLATE blobs, which Foundation reads with
NSData.decompressed(using: .zlib).
"""
import json
import re
import shutil
import sqlite3
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "ios" / "Bayan" / "Resources"
MUSHAF = ROOT / "src" / "features" / "text-mushaf"
CONTENT = ROOT / "assets" / "content-raw"

PAGES = 604
VERSES = 6236


def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def deflate(text):
    encoder = zlib.compressobj(9, zlib.DEFLATED, -15)
    return encoder.compress(text.encode("utf-8")) + encoder.flush()


def layout(page):
    """Compact page layout: [[type, surah, centered, [[code, surah, verse, isEnd], ...]], ...]"""
    data = load(MUSHAF / "data" / f"page-{page}.json")
    if data["pageNumber"] != page or len(data["lines"]) != 15:
        raise SystemExit(f"page {page}: invalid layout")
    kinds = {"text": 0, "surah_name": 1, "basmallah": 2}
    lines = []
    for line in data["lines"][: data["contentLineCount"]]:
        words = [
            [w["code_v2"], w["surah"], w["verse"], 1 if w["charType"] == "end" else 0]
            for w in line["words"]
        ]
        lines.append([kinds[line["type"]], line.get("surahNumber") or 0, int(line["centered"]), words])
    return json.dumps(lines, ensure_ascii=False, separators=(",", ":"))


def build_database():
    target = OUT / "Data" / "content.db"
    target.unlink(missing_ok=True)
    db = sqlite3.connect(target)
    db.executescript(
        """
        PRAGMA page_size = 4096;
        CREATE TABLE ayat (
          surah INTEGER NOT NULL, ayah INTEGER NOT NULL, page INTEGER NOT NULL,
          text TEXT NOT NULL, normalized TEXT NOT NULL,
          PRIMARY KEY (surah, ayah)) WITHOUT ROWID;
        CREATE INDEX ayat_page ON ayat(page);
        CREATE TABLE pages (page INTEGER PRIMARY KEY, layout TEXT NOT NULL);
        CREATE TABLE tafsir (
          book INTEGER NOT NULL, surah INTEGER NOT NULL, ayah INTEGER NOT NULL, text BLOB NOT NULL,
          PRIMARY KEY (book, surah, ayah));
        CREATE TABLE translation (
          surah INTEGER NOT NULL, ayah INTEGER NOT NULL, text TEXT NOT NULL, footnotes TEXT NOT NULL,
          PRIMARY KEY (surah, ayah)) WITHOUT ROWID;
        CREATE TABLE asbab (
          surah INTEGER NOT NULL, ayah INTEGER NOT NULL, position INTEGER NOT NULL,
          source TEXT NOT NULL, text TEXT NOT NULL, PRIMARY KEY (surah, ayah, position)) WITHOUT ROWID;
        CREATE TABLE similar (
          surah INTEGER NOT NULL, ayah INTEGER NOT NULL, position INTEGER NOT NULL,
          match_surah INTEGER NOT NULL, match_ayah INTEGER NOT NULL,
          words INTEGER NOT NULL, score INTEGER NOT NULL,
          PRIMARY KEY (surah, ayah, position)) WITHOUT ROWID;
        CREATE TABLE hizb (page INTEGER NOT NULL, position INTEGER PRIMARY KEY, label TEXT NOT NULL);
        """
    )
    source = sqlite3.connect(f"file:{(ROOT / 'assets/quran-search.db').as_posix()}?mode=ro", uri=True)
    rows = source.execute(
        "SELECT surah_number, ayah_number, page_number, text_uthmani, normalized_text FROM ayat"
    ).fetchall()
    db.executemany("INSERT INTO ayat VALUES (?,?,?,?,?)", rows)
    db.executemany("INSERT INTO pages VALUES (?,?)", [(p, layout(p)) for p in range(1, PAGES + 1)])

    for path in sorted(CONTENT.glob("tafsir-*.dbjson")):
        book = load(path)
        db.executemany(
            "INSERT INTO tafsir VALUES (?,?,?,?)",
            [
                (book["tafseerId"], int(s), int(a), deflate(text))
                for s, verses in book["surahs"].items()
                for a, text in verses.items()
            ],
        )
    translation = load(CONTENT / "translation-en.dbjson")
    db.executemany(
        "INSERT INTO translation VALUES (?,?,?,?)",
        [
            (int(s), int(a), verse["text"], verse.get("footnotes") or "")
            for s, verses in translation["surahs"].items()
            for a, verse in verses.items()
        ],
    )
    # A verse split over two pages may be listed under both; keep each text once.
    asbab = {}
    for path in sorted((ROOT / "assets/data/asbab").glob("page-*.json")):
        for key, entries in load(path).items():
            known = asbab.setdefault(tuple(map(int, key.split(":"))), [])
            known.extend(e for e in entries if e not in known)
    db.executemany(
        "INSERT INTO asbab VALUES (?,?,?,?,?)",
        [(s, a, i, e["source"], e["text"]) for (s, a), es in asbab.items() for i, e in enumerate(es)],
    )
    similar = load(ROOT / "assets/data/mutashabihat/matching-ayah.json")
    db.executemany(
        "INSERT INTO similar VALUES (?,?,?,?,?,?,?)",
        [
            (*map(int, key.split(":")), i, *map(int, m["matched_ayah_key"].split(":")),
             m["matched_words_count"], m["score"])
            for key, matches in similar.items()
            for i, m in enumerate(matches)
        ],
    )
    labels = load(ROOT / "assets/hizb-page-labels.json")
    db.executemany("INSERT INTO hizb VALUES (?,?,?)", [(l["page"], i, l["label"]) for i, l in enumerate(labels)])
    db.commit()

    def count(sql):
        return db.execute(sql).fetchone()[0]

    assert count("SELECT COUNT(*) FROM ayat") == VERSES
    assert count("SELECT COUNT(*) FROM pages") == PAGES
    assert count("SELECT COUNT(*) FROM translation") == VERSES
    for (book,) in db.execute("SELECT DISTINCT book FROM tafsir").fetchall():
        assert count(f"SELECT COUNT(*) FROM tafsir WHERE book = {book}") == VERSES, book
    db.execute("VACUUM")
    db.close()
    print(f"content.db {target.stat().st_size / 1048576:.1f} MB")


def copy_fonts():
    pages = OUT / "PageFonts"
    for page in range(1, PAGES + 1):
        shutil.copyfile(MUSHAF / "assets/fonts/ttf" / f"p{page}.ttf", pages / f"p{page}.ttf")
    fonts = OUT / "Fonts"
    google = ROOT / "node_modules/@expo-google-fonts"
    shutil.copyfile(MUSHAF / "assets/fonts/surah-name-v4.ttf", fonts / "surah-name-v4.ttf")
    for source in (
        google / "tajawal/400Regular/Tajawal_400Regular.ttf",
        google / "tajawal/700Bold/Tajawal_700Bold.ttf",
        google / "amiri-quran/400Regular/AmiriQuran_400Regular.ttf",
    ):
        if source.exists():
            shutil.copyfile(source, fonts / source.name)
        elif not (fonts / source.name).exists():
            raise SystemExit(f"missing {source}; run npm install first")


def copy_frame():
    code = (MUSHAF / "SurahHeader.tsx").read_text(encoding="utf-8")
    path = re.search(r'SURAH_FRAME_PATH = "([^"]+)"', code).group(1)
    (OUT / "Data/surah-frame.txt").write_text(path, encoding="ascii")


if __name__ == "__main__":
    for folder in ("Data", "Fonts", "PageFonts"):
        (OUT / folder).mkdir(parents=True, exist_ok=True)
    build_database()
    copy_fonts()
    copy_frame()
    print("resources ready")
