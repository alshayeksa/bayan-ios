import CoreGraphics
import Foundation

/// Everything needed to draw a page, ready in memory.
final class PreparedPage {
    let page: MushafPage
    let font: PageFont
    /// Glyphs per line and word.
    let runs: [[PageFont.GlyphRun]]

    init(page: MushafPage, font: PageFont) {
        self.page = page
        self.font = font
        runs = page.lines.map { $0.words.map { font.run(for: $0.code) } }
    }

    func layout(size: CGSize, mode: PageLayout.Mode) -> PageLayout {
        PageLayout(page: page, advances: runs.map { $0.map(\.advance) }, size: size, mode: mode)
    }
}

/// Loads pages on demand and keeps the ones around the reader in memory.
final class MushafLibrary {
    static let shared = MushafLibrary()

    private let store = ContentStore.shared
    private let cache = NSCache<NSNumber, PreparedPage>()
    private let queue = DispatchQueue(label: "org.quranwaqf.pages", qos: .userInitiated)

    /// The basmallah above a surah is drawn with the glyphs of page 1.
    private(set) lazy var basmallahFont = PageFont(resource: "p1")
    private(set) lazy var basmallahRuns: [PageFont.GlyphRun] = {
        guard let basmallahFont else { return [] }
        return ["\u{FC41}", "\u{FC42}", "\u{FC43}", "\u{FC44}"].map(basmallahFont.run(for:))
    }()
    private(set) lazy var surahNameFont = PageFont(resource: "surah-name-v4")

    private init() { cache.countLimit = 24 }

    func page(_ number: Int) -> PreparedPage? {
        let key = NSNumber(value: number)
        if let cached = cache.object(forKey: key) { return cached }
        guard let page = store.page(number), let font = PageFont(resource: "p\(number)") else { return nil }
        let prepared = PreparedPage(page: page, font: font)
        cache.setObject(prepared, forKey: key)
        return prepared
    }

    /// Prepares the pages a reader is about to turn to.
    func preload(around number: Int) {
        queue.async { [weak self] in
            for offset in [1, -1, 2, 3, -2] where (1...QuranIndex.pageCount).contains(number + offset) {
                _ = self?.page(number + offset)
            }
        }
    }
}
