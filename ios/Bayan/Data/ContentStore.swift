import Foundation

struct TafsirBook: Identifiable, Hashable {
    let id: Int
    let name: String

    static let all = [
        TafsirBook(id: 1, name: "التفسير الميسر"),
        TafsirBook(id: 2, name: "تفسير الجلالين"),
        TafsirBook(id: 3, name: "تفسير السعدي"),
        TafsirBook(id: 4, name: "تفسير ابن كثير"),
        TafsirBook(id: 7, name: "تفسير القرطبي"),
        TafsirBook(id: 8, name: "تفسير الطبري")
    ]

    static func find(_ id: Int) -> TafsirBook { all.first { $0.id == id } ?? all[0] }
}

struct VerseTranslation {
    let text: String
    let footnotes: String
}

struct SimilarVerse: Identifiable {
    let reference: VerseReference
    let text: String
    let matchedWords: Int
    let score: Int
    var id: VerseKey { reference.verse }
}

struct VerseSearchResult: Identifiable {
    let reference: VerseReference
    let text: String
    var id: VerseKey { reference.verse }
}

/// The bundled, read-only library: verses, page layouts, tafsir, translation.
/// Nothing is loaded up front; each call reads just what it returns.
final class ContentStore {
    static let shared = ContentStore()

    private let database: SQLiteDatabase
    private let hizbLabels: [(page: Int, label: String)]

    private init() {
        // The file ships inside the app; without it there is no app to run.
        guard let url = Bundle.main.url(forResource: "content", withExtension: "db") else {
            fatalError("content.db is missing from the bundle; run ios/scripts/build_resources.py")
        }
        do {
            let database = try SQLiteDatabase(url: url, immutable: true)
            self.database = database
            hizbLabels = try database.query("SELECT page, label FROM hizb ORDER BY position") {
                (page: $0.int(0), label: $0.text(1))
            }
        } catch {
            fatalError("content.db cannot be read: \(error)")
        }
    }

    private static func parameters(_ verse: VerseKey) -> [SQLiteDatabase.Value] {
        [.int(verse.surah), .int(verse.ayah)]
    }

    // MARK: - Pages

    func page(_ number: Int) -> MushafPage? {
        let layout = try? database.query("SELECT layout FROM pages WHERE page = ?", [.int(number)]) { $0.text(0) }.first
        return layout.flatMap { try? MushafPage(number: number, json: Data($0.utf8)) }
    }

    func pageNumber(of verse: VerseKey) -> Int? {
        try? database.query(
            "SELECT page FROM ayat WHERE surah = ? AND ayah = ?", Self.parameters(verse)
        ) { $0.int(0) }.first
    }

    func firstVerse(onPage page: Int) -> VerseKey? {
        try? database.query(
            "SELECT surah, ayah FROM ayat WHERE page = ? ORDER BY surah, ayah LIMIT 1", [.int(page)]
        ) { VerseKey(surah: $0.int(0), ayah: $0.int(1)) }.first
    }

    func hizbLabel(forPage page: Int) -> String {
        let label = hizbLabels.last { $0.page <= page }?.label ?? hizbLabels.first?.label ?? ""
        return QuranIndex.vocalisedHizbLabel(label)
    }

    // MARK: - Verses

    func text(of verse: VerseKey) -> String? {
        try? database.query(
            "SELECT text FROM ayat WHERE surah = ? AND ayah = ?", Self.parameters(verse)
        ) { $0.text(0) }.first
    }

    /// The verse followed by its reference, for copying and sharing.
    func shareText(for verse: VerseKey) -> String? {
        text(of: verse).map { "\($0)\n\n\(QuranIndex.surahName(verse.surah)) — الآية \(verse.ayah.arabic)" }
    }

    func search(_ query: String) throws -> [VerseSearchResult] {
        let normalized = ArabicSearch.normalize(query)
        guard !normalized.isEmpty else { return [] }
        let phrases = ArabicSearch.phrases(for: normalized)
        let wholeWords = "(' ' || normalized || ' ') LIKE ?"

        // 1. The phrase itself, or a close spelling, as whole words.
        var rows = try verses(
            matching: phrases.map { _ in wholeWords }.joined(separator: " OR "),
            phrases.map { "% \($0) %" }
        )
        // 2. Every word of the query, in any order.
        if rows.isEmpty {
            let variants = normalized.split(separator: " ").map { ArabicSearch.variants(of: String($0)) }
            rows = try verses(
                matching: variants
                    .map { "(" + $0.map { _ in wholeWords }.joined(separator: " OR ") + ")" }
                    .joined(separator: " AND "),
                variants.flatMap { $0 }.map { "% \($0) %" }
            )
        }
        // 3. A part of a word, for queries still being typed.
        if rows.isEmpty, normalized.count >= 2 {
            rows = try verses(matching: "normalized LIKE ?", ["%\(normalized)%"])
        }
        return rows
            .map { (row: $0, score: ArabicSearch.score(text: $0.normalized, query: normalized, phrases: phrases)) }
            .sorted { ($1.score, $0.row.result.id) < ($0.score, $1.row.result.id) }
            .prefix(60)
            .map(\.row.result)
    }

    private func verses(
        matching condition: String, _ parameters: [String]
    ) throws -> [(result: VerseSearchResult, normalized: String)] {
        try database.query(
            "SELECT surah, ayah, page, text, normalized FROM ayat WHERE \(condition) LIMIT 400",
            parameters.map { .text($0) }
        ) { row in
            let verse = VerseKey(surah: row.int(0), ayah: row.int(1))
            return (
                VerseSearchResult(reference: VerseReference(verse: verse, page: row.int(2)), text: row.text(3)),
                row.text(4)
            )
        }
    }

    // MARK: - Study material

    func tafsir(_ book: TafsirBook, for verse: VerseKey) -> String? {
        let blob = try? database.query(
            "SELECT text FROM tafsir WHERE book = ? AND surah = ? AND ayah = ?",
            [.int(book.id)] + Self.parameters(verse)
        ) { $0.blob(0) }.first
        guard let blob, let text = try? (blob as NSData).decompressed(using: .zlib) else { return nil }
        return String(data: text as Data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func translation(of verse: VerseKey) -> VerseTranslation? {
        try? database.query(
            "SELECT text, footnotes FROM translation WHERE surah = ? AND ayah = ?", Self.parameters(verse)
        ) { VerseTranslation(text: $0.text(0), footnotes: $0.text(1)) }.first
    }

    func revelationReasons(for verse: VerseKey) -> [String] {
        (try? database.query(
            "SELECT text FROM asbab WHERE surah = ? AND ayah = ? ORDER BY position", Self.parameters(verse)
        ) { $0.text(0) }) ?? []
    }

    func similarVerses(to verse: VerseKey) -> [SimilarVerse] {
        (try? database.query(
            """
            SELECT a.surah, a.ayah, a.page, a.text, s.words, s.score
            FROM similar s JOIN ayat a ON a.surah = s.match_surah AND a.ayah = s.match_ayah
            WHERE s.surah = ? AND s.ayah = ? ORDER BY s.position
            """,
            Self.parameters(verse)
        ) { row in
            SimilarVerse(
                reference: VerseReference(verse: VerseKey(surah: row.int(0), ayah: row.int(1)), page: row.int(2)),
                text: row.text(3),
                matchedWords: row.int(4),
                score: row.int(5)
            )
        }) ?? []
    }
}
