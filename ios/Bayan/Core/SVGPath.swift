import Foundation

/// Minimal reader for SVG path data, enough for the surah header ornament.
enum SVGPath {
    enum Element: Equatable {
        case move(CGPoint)
        case line(CGPoint)
        case quad(CGPoint, control: CGPoint)
        case cubic(CGPoint, control1: CGPoint, control2: CGPoint)
        case close
    }

    /// Returns nil when the data is malformed or uses an unsupported command.
    static func parse(_ text: String) -> [Element]? {
        var scanner = Scanner(text)
        var elements: [Element] = []
        var current = CGPoint.zero
        var start = CGPoint.zero
        var lastQuadControl: CGPoint?
        var command: Character = " "

        while let next = scanner.nextCommand(after: command) {
            command = next
            let origin = command.isLowercase ? current : .zero
            func point() -> CGPoint? {
                guard let x = scanner.number(), let y = scanner.number() else { return nil }
                return CGPoint(x: origin.x + x, y: origin.y + y)
            }
            var quadControl: CGPoint?

            switch Character(command.uppercased()) {
            case "M":
                guard let target = point() else { return nil }
                elements.append(.move(target))
                current = target
                start = target
                // Further pairs after a move are lines.
                command = command.isLowercase ? "l" : "L"
            case "L":
                guard let target = point() else { return nil }
                elements.append(.line(target))
                current = target
            case "H":
                guard let x = scanner.number() else { return nil }
                current.x = origin.x + x
                elements.append(.line(current))
            case "V":
                guard let y = scanner.number() else { return nil }
                current.y = origin.y + y
                elements.append(.line(current))
            case "Q":
                guard let control = point(), let target = point() else { return nil }
                elements.append(.quad(target, control: control))
                quadControl = control
                current = target
            case "T":
                guard let target = point() else { return nil }
                let control = lastQuadControl.map {
                    CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y)
                } ?? current
                elements.append(.quad(target, control: control))
                quadControl = control
                current = target
            case "C":
                guard let control1 = point(), let control2 = point(), let target = point() else { return nil }
                elements.append(.cubic(target, control1: control1, control2: control2))
                current = target
            case "Z":
                elements.append(.close)
                current = start
            default:
                return nil
            }
            lastQuadControl = quadControl
        }
        return scanner.isAtEnd ? elements : nil
    }

    private struct Scanner {
        private let bytes: [UInt8]
        private var index = 0

        init(_ text: String) { bytes = Array(text.utf8) }

        var isAtEnd: Bool { index >= bytes.count }

        private mutating func skipSeparators() {
            while index < bytes.count, bytes[index] <= 32 || bytes[index] == UInt8(ascii: ",") { index += 1 }
        }

        /// The next explicit command, or the previous one when numbers follow.
        mutating func nextCommand(after previous: Character) -> Character? {
            skipSeparators()
            guard index < bytes.count else { return nil }
            let character = Character(UnicodeScalar(bytes[index]))
            if character.isLetter {
                index += 1
                return character
            }
            return " zZ".contains(previous) ? nil : previous
        }

        mutating func number() -> CGFloat? {
            skipSeparators()
            let begin = index
            var seenDot = false
            var seenExponent = false
            scan: while index < bytes.count {
                switch bytes[index] {
                case 48...57:
                    break
                case UInt8(ascii: "-"), UInt8(ascii: "+"):
                    // A sign starts a new number unless it belongs to an exponent.
                    let followsExponent = index > begin && (bytes[index - 1] | 32) == UInt8(ascii: "e")
                    if index > begin && !followsExponent { break scan }
                case UInt8(ascii: "."):
                    if seenDot || seenExponent { break scan }
                    seenDot = true
                case UInt8(ascii: "e"), UInt8(ascii: "E"):
                    if seenExponent || index == begin { break scan }
                    seenExponent = true
                default:
                    break scan
                }
                index += 1
            }
            return Double(String(decoding: bytes[begin..<index], as: UTF8.self)).map { CGFloat($0) }
        }
    }
}
