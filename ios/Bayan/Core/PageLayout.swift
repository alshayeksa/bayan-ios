import Foundation

/// Geometry of one page: where each word sits, at which size. Pure arithmetic on
/// the advances read from the page font, so nothing is ever measured on screen
/// and a page is ready in its first frame.
struct PageLayout {
    struct WordBox {
        let wordIndex: Int
        let verse: VerseKey
        /// Left edge of the word's advance box, in points.
        let x: CGFloat
        let width: CGFloat
        var maxX: CGFloat { x + width }
    }

    struct LineBox {
        /// The full horizontal band the line owns.
        let frame: CGRect
        /// Horizontal compression applied to glyphs, 1 for almost every line.
        let scaleX: CGFloat
        let words: [WordBox]
    }

    enum Mode {
        /// The whole page fits the given size (portrait).
        case fit
        /// Glyphs fill the width and the page grows taller than the screen.
        case fillWidth
    }

    enum Metrics {
        static let horizontalPadding: CGFloat = 7
        static let verticalPadding: CGFloat = 8
        /// Font size per point of text width, calibrated so that a full printed
        /// line of the Madinah mushaf fills the row.
        static let fontPerWidth: CGFloat = 19.86351963496618 / 358
        static let maxFontPerSlot: CGFloat = 0.72
        static let openingFontPerSlot: CGFloat = 0.48
        static let scrollingLineHeight: CGFloat = 1.7
        /// Width of a word space. The page fonts carry no space glyph.
        static let spaceEm: CGFloat = 0.24
        static let minimumGapEm: CGFloat = 0.06
        /// Lines filling less than this are short surah endings and stay
        /// centred; every full line of the mushaf is above it.
        static let justifyThreshold: CGFloat = 0.72
    }

    let size: CGSize
    let fontSize: CGFloat
    let lines: [LineBox]

    static func scrollingHeight(forWidth width: CGFloat) -> CGFloat {
        let font = Metrics.fontPerWidth * textWidth(forWidth: width)
        return font * Metrics.scrollingLineHeight * CGFloat(MushafPage.lineCount) + Metrics.verticalPadding * 2
    }

    private static func textWidth(forWidth width: CGFloat) -> CGFloat {
        max(1, width - Metrics.horizontalPadding * 2)
    }

    /// - Parameter advances: word advances in em, per line and word.
    init(page: MushafPage, advances: [[CGFloat]], size: CGSize, mode: Mode) {
        let textWidth = Self.textWidth(forWidth: size.width)
        let slot = max(1, (size.height - Metrics.verticalPadding * 2) / CGFloat(MushafPage.lineCount))
        let fontSize = Self.fontSize(page: page, advances: advances, textWidth: textWidth, slot: slot, mode: mode)

        // The opening pages print eight lines; keep that block in the middle.
        let emptySlots = page.isOpening ? max(0, MushafPage.lineCount - page.lines.count) : 0
        let top = Metrics.verticalPadding + CGFloat(emptySlots) * slot / 2

        self.size = size
        self.fontSize = fontSize
        lines = page.lines.enumerated().map { index, line in
            let frame = CGRect(
                x: Metrics.horizontalPadding,
                y: top + CGFloat(index) * slot,
                width: textWidth,
                height: slot
            )
            guard line.kind == .text, !line.words.isEmpty else {
                return LineBox(frame: frame, scaleX: 1, words: [])
            }
            return Self.row(
                line: line,
                widths: advances[index].map { $0 * fontSize },
                frame: frame,
                fontSize: fontSize,
                alwaysCentered: page.isOpening
            )
        }
    }

    private static func naturalEm(_ words: [CGFloat]) -> CGFloat {
        words.reduce(0, +) + Metrics.spaceEm * CGFloat(max(0, words.count - 1))
    }

    private static func fontSize(
        page: MushafPage, advances: [[CGFloat]], textWidth: CGFloat, slot: CGFloat, mode: Mode
    ) -> CGFloat {
        let widthFont = Metrics.fontPerWidth * textWidth
        if page.isOpening {
            let widest = advances.map(naturalEm).max() ?? 0
            let fitting = widest > 0 ? textWidth * 0.86 / widest : widthFont
            return max(1, min(fitting, slot * Metrics.openingFontPerSlot))
        }
        switch mode {
        case .fit: return max(1, min(widthFont, slot * Metrics.maxFontPerSlot))
        case .fillWidth: return max(1, widthFont)
        }
    }

    private static func row(
        line: MushafPage.Line, widths: [CGFloat], frame: CGRect, fontSize: CGFloat, alwaysCentered: Bool
    ) -> LineBox {
        let wordsWidth = widths.reduce(0, +)
        let gapCount = CGFloat(widths.count - 1)
        let naturalWidth = wordsWidth + gapCount * Metrics.spaceEm * fontSize
        let centered = line.isCentered || alwaysCentered
            || naturalWidth / frame.width < Metrics.justifyThreshold

        // Never let words touch or leave the row: compress the few lines whose
        // words alone would not leave a visible gap.
        let minimumWidth = wordsWidth + gapCount * Metrics.minimumGapEm * fontSize
        let scaleX = minimumWidth > frame.width ? frame.width / minimumWidth : 1

        var gap: CGFloat = 0
        if gapCount > 0 {
            gap = (frame.width / scaleX - wordsWidth) / gapCount
            if centered { gap = min(gap, Metrics.spaceEm * fontSize) }
        }

        let rowWidth = (wordsWidth + gap * gapCount) * scaleX
        // A lone word has no gap to stretch, so it is centred as well.
        var right = centered || gapCount == 0 ? frame.midX + rowWidth / 2 : frame.maxX
        var boxes: [WordBox] = []
        boxes.reserveCapacity(widths.count)
        for (index, width) in widths.enumerated() {
            let scaled = width * scaleX
            boxes.append(WordBox(wordIndex: index, verse: line.words[index].verse, x: right - scaled, width: scaled))
            right -= scaled + gap * scaleX
        }
        return LineBox(frame: frame, scaleX: scaleX, words: boxes)
    }

    // MARK: - Verses

    /// The verse under a touch: the word whose box is nearest on that line.
    func verse(at point: CGPoint) -> VerseKey? {
        guard let line = lines.first(where: { point.y >= $0.frame.minY && point.y < $0.frame.maxY }) else { return nil }
        func distance(_ word: WordBox) -> CGFloat { max(0, word.x - point.x, point.x - word.maxX) }
        guard let nearest = line.words.min(by: { distance($0) < distance($1) }),
              distance(nearest) <= fontSize else { return nil }
        return nearest.verse
    }

    /// One rectangle per line covered by the verse.
    func highlightRects(for verse: VerseKey) -> [CGRect] {
        lines.compactMap { line in
            let words = line.words.filter { $0.verse == verse }
            guard let first = words.first, let last = words.last else { return nil }
            let inset = line.frame.height * 0.1
            return CGRect(
                x: last.x - 3,
                y: line.frame.minY + inset,
                width: first.maxX - last.x + 6,
                height: line.frame.height - inset * 2
            )
        }
    }
}
