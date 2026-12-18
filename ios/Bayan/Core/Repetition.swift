import Foundation

/// How many times a verse is heard before playback moves on.
enum RepeatMode: Int, CaseIterable, Identifiable {
    case off = 1
    case twice = 2
    case three = 3
    case five = 5
    case endless = -1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .off: return "بدون تكرار"
        case .twice: return "مرتان"
        case .three: return "٣ مرات"
        case .five: return "٥ مرات"
        case .endless: return "تكرار مستمر"
        }
    }

    /// Plays still owed after the first one; nil means without end.
    var extraPlays: Int? { self == .endless ? nil : rawValue - 1 }
}

/// Decides what follows a verse that has just finished.
struct PlaybackQueue {
    enum Step: Equatable {
        case replay
        case advance(VerseKey)
        case stop
    }

    /// Plays still owed to the current verse; nil means without end.
    private var remaining: Int?

    init(mode: RepeatMode) { remaining = mode.extraPlays }

    mutating func next(after verse: VerseKey, continues: Bool) -> Step {
        guard let owed = remaining else { return .replay }
        if owed > 0 {
            remaining = owed - 1
            return .replay
        }
        guard continues, let following = QuranIndex.verse(after: verse) else { return .stop }
        return .advance(following)
    }
}
