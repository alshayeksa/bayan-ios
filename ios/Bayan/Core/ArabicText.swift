import Foundation

extension String {
    /// Western digits replaced by Arabic-Indic ones.
    var arabicDigits: String { mappingDigits(from: 0x30, to: 0x0660) }

    /// Arabic-Indic and Persian digits replaced by Western ones, so a number
    /// typed on an Arabic keyboard can be parsed.
    var westernDigits: String {
        mappingDigits(from: 0x0660, to: 0x30).mappingDigits(from: 0x06F0, to: 0x30)
    }

    var parsedNumber: Int? {
        Int(westernDigits.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func mappingDigits(from source: UInt32, to target: UInt32) -> String {
        var result = String.UnicodeScalarView()
        for scalar in unicodeScalars {
            if scalar.value >= source, scalar.value < source + 10,
               let mapped = Unicode.Scalar(scalar.value - source + target) {
                result.append(mapped)
            } else {
                result.append(scalar)
            }
        }
        return String(result)
    }
}

extension Int {
    var arabic: String { String(self).arabicDigits }
}

/// Query preparation for verse search. Mirrors the normalisation used to build
/// the `normalized` column, so both sides of the comparison agree.
enum ArabicSearch {
    static func normalize(_ input: String) -> String {
        let source = input.unicodeScalars.filter { !isDiacritic($0) }.map { $0 }
        var scalars = String.UnicodeScalarView()
        var index = 0
        while index < source.count {
            switch source[index] {
            case "\u{0621}":
                // Hamza followed by alef is written as a plain alef; a lone hamza is dropped.
                if index + 1 < source.count, source[index + 1] == "\u{0627}" {
                    scalars.append("\u{0627}")
                    index += 1
                }
            case "\u{0671}", "\u{0623}", "\u{0625}", "\u{0622}": scalars.append("\u{0627}") // ٱ أ إ آ
            case "\u{0649}", "\u{0626}": scalars.append("\u{064A}") // ى ئ
            case "\u{0624}": scalars.append("\u{0648}") // ؤ
            case "\u{0629}": scalars.append("\u{0647}") // ة
            case "\u{0640}": break // tatweel
            default: scalars.append(source[index])
            }
            index += 1
        }
        return String(scalars).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func isDiacritic(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0610...0x061A, 0x064B...0x065F, 0x0670, 0x06D6...0x06ED: return true
        default: return false
        }
    }

    private static let aliases: [[String]] = [
        ["ابراهيم", "ابرهيم"],
        ["اسماعيل", "اسمعيل"],
        ["السماوات", "السموات", "السموت"],
        ["سماوات", "سموات", "سموت"]
    ]

    /// Spellings of a word that the Uthmani text may use instead.
    static func variants(of word: String) -> [String] {
        var result = [word]
        func add(_ candidate: String) {
            if !candidate.isEmpty, !result.contains(candidate) { result.append(candidate) }
        }
        if word.hasSuffix("اه") { add(String(word.dropLast(2)) + "وه") }
        if word.hasSuffix("وه") { add(String(word.dropLast(2)) + "اه") }
        for group in aliases where group.contains(word) { group.forEach(add) }
        return result
    }

    /// Whole-phrase spellings to look for, at most twelve.
    static func phrases(for normalizedQuery: String) -> [String] {
        let tokens = normalizedQuery.split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return [] }
        var phrases = [""]
        for token in tokens {
            var next: [String] = []
            for prefix in phrases {
                for variant in variants(of: token).prefix(3) where next.count < 12 {
                    next.append(prefix.isEmpty ? variant : prefix + " " + variant)
                }
            }
            phrases = next
        }
        return phrases
    }

    /// Higher is better: the exact query first, then close spellings.
    static func score(text: String, query: String, phrases: [String]) -> Int {
        var score = 0
        if let range = text.range(of: query) {
            score += 1000 + max(0, 200 - text.distance(from: text.startIndex, to: range.lowerBound))
        }
        for phrase in phrases where phrase != query && text.contains(phrase) { score += 400 }
        return score
    }
}
