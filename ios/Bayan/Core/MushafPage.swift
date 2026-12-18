import Foundation

/// One printed page of the Madinah mushaf in QCF V2 encoding: every word is a
/// short run of characters that only the page's own font can draw.
struct MushafPage: Sendable {
    struct Word: Sendable {
        let code: String
        let verse: VerseKey
        /// The ornamental verse number that closes a verse.
        let isVerseEnd: Bool
    }

    enum LineKind: Int, Sendable {
        case text = 0
        case surahName = 1
        case basmallah = 2
    }

    struct Line: Sendable {
        let kind: LineKind
        let surah: Int
        let isCentered: Bool
        let words: [Word]
    }

    static let lineCount = 15

    let number: Int
    let lines: [Line]

    /// Al-Fatihah and the start of Al-Baqarah use the short opening layout.
    var isOpening: Bool { number <= 2 }

    var firstVerse: VerseKey? { verses.first }

    /// Verses on the page in reading order.
    var verses: [VerseKey] {
        var result: [VerseKey] = []
        for line in lines {
            for word in line.words where result.last != word.verse { result.append(word.verse) }
        }
        return result
    }

    /// Surahs with a verse on the page, in reading order.
    var surahs: [Int] {
        var result: [Int] = []
        for verse in verses where result.last != verse.surah { result.append(verse.surah) }
        return result
    }

    /// 1-based line on which a verse starts, or nil when it is not on this page.
    func firstLine(of verse: VerseKey) -> Int? {
        lines.firstIndex { line in line.words.contains { $0.verse == verse } }.map { $0 + 1 }
    }

    var headerTitle: String { QuranIndex.headerTitle(forSurahs: surahs) }

    var juzTitle: String {
        firstVerse.map { QuranIndex.juzTitle(QuranIndex.juzNumber(containing: $0)) } ?? ""
    }
}

extension MushafPage {
    enum DecodingFailure: Error { case malformed(page: Int) }

    /// Decodes the compact array written by ios/scripts/build_resources.py:
    /// `[[kind, surah, centered, [[code, surah, ayah, isEnd], ...]], ...]`
    init(number: Int, json: Data) throws {
        let failure = DecodingFailure.malformed(page: number)
        guard let rawLines = try JSONSerialization.jsonObject(with: json) as? [[Any]] else { throw failure }

        func integer(_ value: Any) throws -> Int {
            guard let number = value as? NSNumber else { throw failure }
            return number.intValue
        }

        self.number = number
        lines = try rawLines.map { raw -> Line in
            guard raw.count == 4,
                  let kind = LineKind(rawValue: try integer(raw[0])),
                  let rawWords = raw[3] as? [[Any]] else { throw failure }
            let words = try rawWords.map { word -> Word in
                guard word.count == 4, let code = word[0] as? String else { throw failure }
                return Word(
                    code: code,
                    verse: VerseKey(surah: try integer(word[1]), ayah: try integer(word[2])),
                    isVerseEnd: try integer(word[3]) == 1
                )
            }
            return Line(
                kind: kind,
                surah: try integer(raw[1]),
                isCentered: try integer(raw[2]) == 1,
                words: words
            )
        }
    }
}
