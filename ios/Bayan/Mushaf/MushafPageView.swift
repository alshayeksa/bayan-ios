import CoreText
import UIKit

/// Draws one mushaf page with CoreText and reports touches on its verses.
final class MushafPageView: UIView {
    struct Appearance: Equatable {
        var colors: Palette.PageColors
        var mode: PageLayout.Mode = .fit
    }

    var onTap: ((VerseReference) -> Void)?
    var onLongPress: ((VerseReference) -> Void)?
    var onDoubleTap: (() -> Void)?

    private(set) var pageNumber = 0
    private var prepared: PreparedPage?
    private var layout: PageLayout?
    private var appearance: Appearance
    private var highlightedVerse: VerseKey?

    init(appearance: Appearance) {
        self.appearance = appearance
        super.init(frame: .zero)
        contentMode = .redraw
        isOpaque = true
        backgroundColor = UIColor(hex: appearance.colors.background)
        addGestures()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func show(page number: Int) {
        guard number != pageNumber else { return }
        pageNumber = number
        prepared = MushafLibrary.shared.page(number)
        invalidateLayout()
    }

    func update(appearance: Appearance, highlightedVerse: VerseKey?) {
        if self.appearance != appearance {
            if self.appearance.mode != appearance.mode { layout = nil }
            self.appearance = appearance
            backgroundColor = UIColor(hex: appearance.colors.background)
            setNeedsDisplay()
        }
        if self.highlightedVerse != highlightedVerse {
            self.highlightedVerse = highlightedVerse
            setNeedsDisplay()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if layout?.size != bounds.size { invalidateLayout() }
    }

    private func invalidateLayout() {
        layout = nil
        verseElements = nil
        setNeedsDisplay()
    }

    private func currentLayout() -> PageLayout? {
        if let layout { return layout }
        guard let prepared, bounds.width > 1, bounds.height > 1 else { return nil }
        let result = prepared.layout(size: bounds.size, mode: appearance.mode)
        layout = result
        return result
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.setFillColor(UIColor(hex: appearance.colors.background).cgColor)
        context.fill(bounds)
        guard let prepared, let layout = currentLayout() else { return }

        if let highlightedVerse { drawHighlight(layout.highlightRects(for: highlightedVerse), in: context) }

        let ink = UIColor(hex: appearance.colors.ink).cgColor
        let font = prepared.font.font(size: layout.fontSize)
        for (index, line) in layout.lines.enumerated() {
            let source = prepared.page.lines[index]
            switch source.kind {
            case .text:
                context.setFillColor(ink)
                for word in line.words {
                    draw(
                        prepared.runs[index][word.wordIndex], font: font, fontSize: layout.fontSize,
                        x: word.x, line: line.frame, scaleX: line.scaleX, in: context
                    )
                }
            case .surahName:
                drawSurahHeader(source.surah, in: line.frame, context: context)
            case .basmallah:
                context.setFillColor(ink)
                drawBasmallah(in: line.frame, fontSize: layout.fontSize, context: context)
            }
        }
    }

    private func drawHighlight(_ rects: [CGRect], in context: CGContext) {
        let color = UIColor(hex: appearance.colors.selection, alpha: appearance.colors.selectionOpacity)
        context.setFillColor(color.cgColor)
        for rect in rects {
            context.addPath(UIBezierPath(roundedRect: rect, cornerRadius: min(8, rect.height / 4)).cgPath)
        }
        context.fillPath()
    }

    /// Draws a run with its advance box starting at `x`, vertically centred on
    /// the line by the font's own ascent and descent.
    private func draw(
        _ run: PageFont.GlyphRun, font: CTFont, fontSize: CGFloat,
        x: CGFloat, line: CGRect, scaleX: CGFloat, in context: CGContext
    ) {
        guard !run.glyphs.isEmpty else { return }
        let baseline = line.midY + (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
        context.saveGState()
        // CoreText draws upwards; UIKit's axis points down.
        context.textMatrix = .identity
        context.translateBy(x: x, y: baseline)
        context.scaleBy(x: scaleX, y: -1)
        let positions = run.offsets.map { CGPoint(x: $0 * fontSize, y: 0) }
        CTFontDrawGlyphs(font, run.glyphs, positions, run.glyphs.count, context)
        context.restoreGState()
    }

    private func drawBasmallah(in frame: CGRect, fontSize: CGFloat, context: CGContext) {
        let library = MushafLibrary.shared
        guard let font = library.basmallahFont?.font(size: fontSize) else { return }
        let runs = library.basmallahRuns
        let space = PageLayout.Metrics.spaceEm * fontSize
        let width = runs.reduce(0) { $0 + $1.advance * fontSize } + space * CGFloat(max(0, runs.count - 1))
        var right = frame.midX + width / 2
        for run in runs {
            right -= run.advance * fontSize
            draw(run, font: font, fontSize: fontSize, x: right, line: frame, scaleX: 1, in: context)
            right -= space
        }
    }

    private func drawSurahHeader(_ surah: Int, in frame: CGRect, context: CGContext) {
        let colors = appearance.colors
        let box = CGRect(
            x: frame.minX, y: frame.minY + frame.height * 0.04, width: frame.width, height: frame.height * 0.92
        )
        context.setFillColor(UIColor(hex: colors.frameBackground).cgColor)
        context.fill(box)

        context.saveGState()
        context.addPath(SurahFrame.path(in: box))
        context.clip()
        let edge = UIColor(hex: colors.frameAccent).cgColor
        let shoulder = UIColor(hex: colors.frameSecondary).cgColor
        let middle = UIColor(hex: colors.framePrimary).cgColor
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [edge, shoulder, middle, middle, shoulder, edge] as CFArray,
            locations: [0, 0.14, 0.32, 0.68, 0.86, 1]
        ) {
            context.drawLinearGradient(
                gradient, start: CGPoint(x: box.minX, y: 0), end: CGPoint(x: box.maxX, y: 0), options: []
            )
        }
        context.restoreGState()

        guard let nameFont = MushafLibrary.shared.surahNameFont,
              let scalar = Unicode.Scalar(UInt32(0xE000 + surah)) else { return }
        let size = min(frame.height * 0.72, frame.width * 0.1)
        let run = nameFont.run(for: String(Character(scalar)))
        context.setFillColor(UIColor(hex: colors.frameTitle).cgColor)
        draw(
            run, font: nameFont.font(size: size), fontSize: size,
            x: box.midX - run.advance * size / 2, line: box, scaleX: 1, in: context
        )
    }

    // MARK: - Touches

    private func addGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap))
        doubleTap.numberOfTapsRequired = 2
        tap.require(toFail: doubleTap)
        let press = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress))
        press.minimumPressDuration = 0.4
        [tap, doubleTap, press].forEach(addGestureRecognizer)
    }

    private func reference(at point: CGPoint) -> VerseReference? {
        currentLayout()?.verse(at: point).map { VerseReference(verse: $0, page: pageNumber) }
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        if let reference = reference(at: recognizer.location(in: self)) { onTap?(reference) }
    }

    @objc private func handleDoubleTap() { onDoubleTap?() }

    @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began,
              let reference = reference(at: recognizer.location(in: self)) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        onLongPress?(reference)
    }

    // MARK: - VoiceOver

    private var verseElements: [VerseElement]?

    /// One element per verse, read from the plain Uthmani text: the glyphs on the
    /// page carry no readable characters.
    override var accessibilityElements: [Any]? {
        get {
            if let verseElements { return verseElements }
            guard let prepared, let layout = currentLayout() else { return nil }
            let elements = prepared.page.verses.map { verse -> VerseElement in
                let element = VerseElement(accessibilityContainer: self)
                let frames = layout.highlightRects(for: verse)
                element.accessibilityFrameInContainerSpace = frames.dropFirst().reduce(frames.first ?? .zero) {
                    $0.union($1)
                }
                element.accessibilityLabel = ContentStore.shared.text(of: verse)
                element.accessibilityValue = "سورة \(QuranIndex.surahName(verse.surah))، الآية \(verse.ayah.arabic)"
                element.accessibilityHint = "انقر مرتين لخيارات الآية"
                element.accessibilityTraits = .button
                let reference = VerseReference(verse: verse, page: pageNumber)
                element.onActivate = { [weak self] in self?.onLongPress?(reference) }
                return element
            }
            verseElements = elements
            return elements
        }
        set { verseElements = newValue as? [VerseElement] }
    }

    private final class VerseElement: UIAccessibilityElement {
        var onActivate: (() -> Void)?
        override func accessibilityActivate() -> Bool {
            onActivate?()
            return true
        }
    }
}

/// The Madinah surah header ornament, stretched to the size of a line.
private enum SurahFrame {
    private static let viewBox = CGRect(x: 0, y: -500, width: 16320, height: 2000)

    private static let outline: CGPath = {
        let path = CGMutablePath()
        guard let url = Bundle.main.url(forResource: "surah-frame", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let elements = SVGPath.parse(text) else { return path }
        for element in elements {
            switch element {
            case .move(let point): path.move(to: point)
            case .line(let point): path.addLine(to: point)
            case .quad(let point, let control): path.addQuadCurve(to: point, control: control)
            case .cubic(let point, let control1, let control2):
                path.addCurve(to: point, control1: control1, control2: control2)
            case .close: path.closeSubpath()
            }
        }
        return path
    }()

    static func path(in box: CGRect) -> CGPath {
        var transform = CGAffineTransform(translationX: box.minX, y: box.minY)
            .scaledBy(x: box.width / viewBox.width, y: box.height / viewBox.height)
            .translatedBy(x: -viewBox.minX, y: -viewBox.minY)
        return outline.copy(using: &transform) ?? outline
    }
}
