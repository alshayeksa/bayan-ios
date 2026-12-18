"""Frames raw simulator screenshots for the App Store: green background, Arabic caption, rounded screen.

    python ios/scripts/frame_screenshots.py RAW_DIR OUT_DIR

RAW_DIR holds phone/*.png and pad/*.png from the "Store screenshots" workflow. Each output keeps
its screenshot's pixel size, which is the size App Store Connect expects for that device.
The page is laid out in HTML and photographed by headless Edge or Chrome, whose text engine
shapes Arabic properly with the app's own Tajawal font.
"""
import html
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

FONTS = Path(__file__).resolve().parent.parent / "Bayan" / "Resources" / "Fonts"

CAPTIONS = {
    "1-page": ("مصحف المدينة بخط واضح", "صفحات فورية وتقليب كالمصحف الورقي"),
    "2-verse": ("كل شيء عند الآية", "تلاوة بصوت ٣٨ قارئًا، وتفسير، وترجمة، وأسباب النزول"),
    "3-home": ("رفيقك اليومي مع القرآن", "تابع قراءتك من حيث توقفت"),
    "4-night": ("وضع ليلي مريح للعين", "قراءة هادئة في أي وقت"),
    "5-ivory": ("ألوان قراءة تناسبك", "لؤلؤي، وأخضر، وعاجي"),
    "6-index": ("فهرس وبحث سريع", "السور والأجزاء، والبحث في نص القرآن"),
    "7-khatmah": ("ختمتك بورد يومي", "خطة تناسبك مع تذكير يومي"),
}

BROWSERS = [
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "google-chrome",
    "chromium",
]

PAGE = """<!DOCTYPE html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8"><style>
@font-face {{ font-family: T; src: url("{bold}"); font-weight: 700; }}
@font-face {{ font-family: T; src: url("{regular}"); font-weight: 400; }}
html, body {{ margin: 0; width: {w}px; height: {h}px; overflow: hidden; }}
body {{
  font-family: T; position: relative;
  background:
    radial-gradient(ellipse {glow_w}px {glow_h}px at 50% 0%, rgba(80, 150, 118, .55), transparent 70%),
    linear-gradient(#1F5B45, #0F3327);
}}
.caption {{ position: absolute; top: {top}px; left: 5%; right: 5%; text-align: center; }}
h1, p {{ white-space: nowrap; }}
h1 {{ margin: 0; color: #FCFDF9; font-weight: 700; font-size: {title}px; line-height: 1.25; }}
.rule {{ width: {rule}px; height: {rule_h}px; background: #D9B86A; margin: {gap}px auto; border-radius: 2px; }}
p {{ margin: 0; color: #E8DCB8; font-size: {subtitle}px; line-height: 1.4; }}
img {{
  position: absolute; left: 50%; transform: translateX(-50%); bottom: {bottom}px;
  width: {sw}px; height: {sh}px; border-radius: {radius}px;
  border: {border}px solid #D9B86A; box-sizing: content-box;
  box-shadow: 0 {shadow_y}px {shadow_blur}px rgba(3, 20, 13, .55);
}}
</style></head><body>
<div class="caption"><h1>{t}</h1><div class="rule"></div><p>{s}</p></div>
<img src="{shot}">
<script>
// Each line stays on one row: shrink it until it fits.
document.fonts.ready.then(() => {{
  for (const el of document.querySelectorAll("h1, p")) {{
    el.style.display = "inline-block";
    const room = document.querySelector(".caption").clientWidth;
    let size = parseFloat(getComputedStyle(el).fontSize);
    while (el.getBoundingClientRect().width > room && size > 12) {{ size -= 1; el.style.fontSize = size + "px"; }}
    el.style.display = "block";
  }}
}});
</script>
</body></html>"""


def browser() -> str:
    for candidate in BROWSERS:
        if os.path.exists(candidate) or shutil.which(candidate):
            return candidate
    sys.exit("Edge or Chrome is needed")


def frame(raw: Path, out: Path, is_pad: bool, exe: str, work: Path):
    title, subtitle = CAPTIONS[raw.stem]
    w, h = Image.open(raw).size
    scale = 0.74 if is_pad else 0.78
    sw, sh = round(w * scale), round(h * scale)
    title_px = round(w * (0.062 if is_pad else 0.082))
    page = PAGE.format(
        bold=(FONTS / "Tajawal_700Bold.ttf").as_uri(), regular=(FONTS / "Tajawal_400Regular.ttf").as_uri(),
        w=w, h=h, glow_w=round(w * 0.9), glow_h=round(h * 0.28),
        top=round(h * (0.05 if is_pad else 0.058)), title=title_px, subtitle=round(title_px * 0.5),
        rule=round(w * 0.12), rule_h=max(3, w // 300), gap=round(title_px * 0.3),
        bottom=round(h * (0.06 if is_pad else 0.035)), sw=sw, sh=sh,
        radius=round(sw * (0.035 if is_pad else 0.11)), border=max(4, w // 220),
        shadow_y=round(w * 0.012), shadow_blur=round(w * 0.05),
        t=html.escape(title), s=html.escape(subtitle), shot=raw.resolve().as_uri(),
    )
    source = work / f"{raw.parent.name}-{raw.stem}.html"
    source.write_text(page, encoding="utf-8")
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [exe, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
         "--allow-file-access-from-files", f"--window-size={w},{h}", f"--screenshot={out.resolve()}",
         "--virtual-time-budget=3000", source.resolve().as_uri()],
        check=True, capture_output=True,
    )
    # App Store Connect refuses images with an alpha channel.
    Image.open(out).convert("RGB").save(out, optimize=True)
    assert Image.open(out).size == (w, h), out


def main():
    raw_dir, out_dir = Path(sys.argv[1]), Path(sys.argv[2])
    exe = browser()
    with tempfile.TemporaryDirectory() as work:
        for folder in ("phone", "pad"):
            for raw in sorted((raw_dir / folder).glob("*.png")):
                frame(raw, out_dir / folder / raw.name, folder == "pad", exe, Path(work))
                print(out_dir / folder / raw.name)


if __name__ == "__main__":
    main()
