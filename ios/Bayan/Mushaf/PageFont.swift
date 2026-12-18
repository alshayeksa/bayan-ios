import CoreGraphics
import CoreText
import Foundation

/// A QCF font read straight from the bundle. Fonts are never registered with the
/// system, so opening one costs a file mapping and nothing else.
final class PageFont {
    struct GlyphRun {
        let glyphs: [CGGlyph]
        /// Horizontal origin of each glyph from the word's left edge, in em.
        let offsets: [CGFloat]
        /// Width of the whole word, in em.
        let advance: CGFloat
    }

    private let cgFont: CGFont
    private let baseFont: CTFont
    private let unitsPerEm: CGFloat
    private let kerning: KernTable

    init?(resource: String) {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "ttf"),
              let provider = CGDataProvider(url: url as CFURL),
              let font = CGFont(provider) else { return nil }
        cgFont = font
        baseFont = CTFontCreateWithGraphicsFont(font, 100, nil, nil)
        unitsPerEm = CGFloat(font.unitsPerEm)
        let kernTag: UInt32 = 0x6B65_726E // 'kern'
        kerning = KernTable(data: font.table(for: kernTag) as Data?)
    }

    func font(size: CGFloat) -> CTFont { CTFontCreateCopyWithAttributes(baseFont, size, nil, nil) }

    /// Glyphs of one word. The text runs right to left, so the first character
    /// is the rightmost and later ones are placed to its left. A zero-width mark
    /// such as a pause sign therefore shares the origin of its word.
    func run(for code: String) -> GlyphRun {
        var glyphs: [CGGlyph] = []
        var advances: [CGFloat] = []
        /// Space or kerning between a glyph and the one to its left.
        var gaps: [CGFloat] = []
        var previous: CGGlyph?

        for unit in code.utf16 {
            // The fonts have no space glyph; a space only moves the pen.
            if unit == 0x20 || unit == 0xA0 {
                if let last = gaps.indices.last { gaps[last] += PageLayout.Metrics.spaceEm }
                previous = nil
                continue
            }
            var character = unit
            var glyph = CGGlyph(0)
            guard CTFontGetGlyphsForCharacters(baseFont, &character, &glyph, 1) else { continue }
            var advance: Int32 = 0
            _ = cgFont.getGlyphAdvances(glyphs: &glyph, count: 1, advances: &advance)
            if let previous, let last = gaps.indices.last {
                gaps[last] += CGFloat(kerning.adjustment(previous, glyph)) / unitsPerEm
            }
            glyphs.append(glyph)
            advances.append(CGFloat(advance) / unitsPerEm)
            gaps.append(0)
            previous = glyph
        }

        var offsets = [CGFloat](repeating: 0, count: glyphs.count)
        var pen: CGFloat = 0
        for index in glyphs.indices.reversed() {
            pen += gaps[index]
            offsets[index] = pen
            pen += advances[index]
        }
        return GlyphRun(glyphs: glyphs, offsets: offsets, advance: pen)
    }
}
