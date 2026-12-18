import Foundation
import Observation

enum ReadingTheme: String, CaseIterable, Identifiable {
    // Raw values match the ones saved by the previous version.
    case pearl = "default"
    case green = "calmGreen"
    case ivory = "ivoryGold"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pearl: return "لؤلؤي"
        case .green: return "أخضر هادئ"
        case .ivory: return "عاجي ذهبي"
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "تلقائي"
        case .light: return "نهاري"
        case .dark: return "ليلي"
        }
    }
}

enum AutoScrollSpeed: String, CaseIterable {
    case slow, medium, fast

    var title: String {
        switch self {
        case .slow: return "بطيء"
        case .medium: return "متوسط"
        case .fast: return "سريع"
        }
    }

    var pointsPerSecond: Double {
        switch self {
        case .slow: return 10
        case .medium: return 18
        case .fast: return 30
        }
    }

    var next: AutoScrollSpeed {
        switch self {
        case .slow: return .medium
        case .medium: return .fast
        case .fast: return .slow
        }
    }
}

/// Reader preferences, saved as they change.
@MainActor
@Observable
final class AppSettings {
    private enum Key {
        static let theme = "reading_theme"
        static let appearance = "appearance"
        static let lastPage = "last_page"
        static let reciter = "selected_reciter"
        static let continuous = "continuous_playback"
        static let repeatMode = "repeat_mode"
        static let tafsir = "tafsir_book"
        static let textScale = "study_text_scale"
        static let scrollSpeed = "auto_scroll_speed"
        static let hintCount = "verse_hint_count"
        static let seenVersion = "whats_new_seen"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var theme: ReadingTheme { didSet { defaults.set(theme.rawValue, forKey: Key.theme) } }
    var appearance: Appearance { didSet { defaults.set(appearance.rawValue, forKey: Key.appearance) } }
    var lastPage: Int { didSet { defaults.set(lastPage, forKey: Key.lastPage) } }
    var reciter: Reciter { didSet { defaults.set(reciter.id, forKey: Key.reciter) } }
    /// Whether recitation moves on to the next verse by itself.
    var continuousPlayback: Bool { didSet { defaults.set(continuousPlayback, forKey: Key.continuous) } }
    var repeatMode: RepeatMode { didSet { defaults.set(repeatMode.rawValue, forKey: Key.repeatMode) } }
    var tafsirBook: TafsirBook { didSet { defaults.set(tafsirBook.id, forKey: Key.tafsir) } }
    var studyTextScale: Double { didSet { defaults.set(studyTextScale, forKey: Key.textScale) } }
    var scrollSpeed: AutoScrollSpeed { didSet { defaults.set(scrollSpeed.rawValue, forKey: Key.scrollSpeed) } }
    var verseHintCount: Int { didSet { defaults.set(verseHintCount, forKey: Key.hintCount) } }
    var seenVersion: String { didSet { defaults.set(seenVersion, forKey: Key.seenVersion) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = defaults.string(forKey: Key.theme).flatMap(ReadingTheme.init) ?? .pearl
        appearance = defaults.string(forKey: Key.appearance).flatMap(Appearance.init) ?? .system
        lastPage = QuranIndex.clampPage(defaults.integer(forKey: Key.lastPage))
        reciter = .find(defaults.string(forKey: Key.reciter))
        continuousPlayback = defaults.bool(forKey: Key.continuous)
        repeatMode = RepeatMode(rawValue: defaults.integer(forKey: Key.repeatMode)) ?? .off
        tafsirBook = .find(defaults.integer(forKey: Key.tafsir))
        studyTextScale = defaults.object(forKey: Key.textScale) as? Double ?? 1
        scrollSpeed = defaults.string(forKey: Key.scrollSpeed).flatMap(AutoScrollSpeed.init) ?? .medium
        verseHintCount = defaults.integer(forKey: Key.hintCount)
        seenVersion = defaults.string(forKey: Key.seenVersion) ?? ""
    }
}
