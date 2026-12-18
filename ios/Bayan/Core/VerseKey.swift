import Foundation

struct VerseKey: Hashable, Comparable, Codable, Sendable {
    let surah: Int
    let ayah: Int

    init(surah: Int, ayah: Int) {
        self.surah = surah
        self.ayah = ayah
    }

    /// Parses "2:255". Rejects anything outside the mushaf.
    init?(_ text: String) {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let surah = Int(parts[0]), (1...114).contains(surah),
              let ayah = Int(parts[1]), ayah >= 1 else { return nil }
        self.init(surah: surah, ayah: ayah)
    }

    var text: String { "\(surah):\(ayah)" }

    static func < (lhs: VerseKey, rhs: VerseKey) -> Bool {
        (lhs.surah, lhs.ayah) < (rhs.surah, rhs.ayah)
    }
}

/// A verse together with the page it was opened from.
struct VerseReference: Identifiable, Hashable, Sendable {
    let verse: VerseKey
    let page: Int
    var id: VerseKey { verse }

    /// "البقرة : ٢٥٥"
    var title: String { "\(QuranIndex.surahName(verse.surah)) : \(verse.ayah.arabic)" }
}
