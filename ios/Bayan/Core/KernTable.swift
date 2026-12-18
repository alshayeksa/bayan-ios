import Foundation

/// Pair adjustments from a TrueType `kern` table (format 0, horizontal).
///
/// Words are drawn glyph by glyph, so the few pairs the QCF fonts adjust (for
/// example the hizb mark that precedes a word) have to be applied by hand.
struct KernTable {
    private var pairs: [UInt32: Int16] = [:]

    init(data: Data?) {
        guard let data else { return }
        let bytes = [UInt8](data)
        func word(_ offset: Int) -> UInt16? {
            guard offset + 1 < bytes.count else { return nil }
            return UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
        }
        guard word(0) == 0, let tableCount = word(2) else { return }
        var subtable = 4
        for _ in 0..<tableCount {
            guard let length = word(subtable + 2), let coverage = word(subtable + 4) else { return }
            if coverage & 1 == 1, coverage >> 8 == 0, let pairCount = word(subtable + 6) {
                for index in 0..<Int(pairCount) {
                    let offset = subtable + 14 + index * 6
                    guard let left = word(offset), let right = word(offset + 2),
                          let value = word(offset + 4) else { return }
                    pairs[Self.key(left, right)] = Int16(bitPattern: value)
                }
            }
            subtable += Int(length)
        }
    }

    private static func key(_ left: UInt16, _ right: UInt16) -> UInt32 { UInt32(left) << 16 | UInt32(right) }

    /// Adjustment in font units between two neighbouring glyphs.
    func adjustment(_ left: UInt16, _ right: UInt16) -> Int { Int(pairs[Self.key(left, right)] ?? 0) }
}
