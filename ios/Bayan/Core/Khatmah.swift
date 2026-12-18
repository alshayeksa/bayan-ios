import Foundation

enum KhatmahPlan: String, Codable, CaseIterable, Identifiable {
    case month, threeMonths, sixMonths, year, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .month: return "ختمة في شهر"
        case .threeMonths: return "ختمة في ٣ أشهر"
        case .sixMonths: return "ختمة في ٦ أشهر"
        case .year: return "ختمة في سنة"
        case .custom: return "خطة مخصصة"
        }
    }

    var subtitle: String {
        switch self {
        case .month: return "ورد يومي ثابت"
        case .threeMonths: return "مناسب للتدرّج"
        case .sixMonths: return "خفيف ومستمر"
        case .year: return "ورد يسير يوميًا"
        case .custom: return "اختر عدد الصفحات بنفسك"
        }
    }

    /// nil when the reader chooses the number.
    var pagesPerDay: Int? {
        switch self {
        case .month: return 20
        case .threeMonths: return 7
        case .sixMonths: return 4
        case .year: return 2
        case .custom: return nil
        }
    }
}

struct ReminderTime: Codable, Hashable {
    var hour: Int
    var minute: Int
    static let standard = ReminderTime(hour: 20, minute: 0)
}

/// Field names match the JSON saved by the previous (React Native) version, so
/// an upgrading reader keeps their khatmah.
struct KhatmahState: Codable, Equatable {
    struct Settings: Codable, Equatable {
        var planId: KhatmahPlan
        var pagesPerDay: Int
        var reminderTime: ReminderTime
        var startDate: String
        var active: Bool
    }

    struct Day: Codable, Equatable {
        var dateKey: String
        var pagesRead: Int
        var completed: Bool
        var goalPages: Int
    }

    var settings: Settings?
    var history: [Day] = []
    var lastCongratulationsDate: String?

    init() {}

    private enum CodingKeys: String, CodingKey {
        case settings, history, lastCongratulationsDate
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        settings = try values.decodeIfPresent(Settings.self, forKey: .settings)
        history = try values.decodeIfPresent([Day].self, forKey: .history) ?? []
        lastCongratulationsDate = try values.decodeIfPresent(String.self, forKey: .lastCongratulationsDate)
    }
}

struct KhatmahSummary: Equatable {
    var totalPages = 0
    var remainingPages = QuranIndex.pageCount
    var progress = 0.0
    var readingDays = 0
    var completedDays = 0
    var currentStreak = 0
    var longestStreak = 0
    var todayPages = 0
    var isTodayComplete = false
    var dailyGoal = 0
    var expectedFinish: Date?

    var percent: Int { Int((progress * 100).rounded()) }
}

extension KhatmahState {
    var isActive: Bool { settings?.active == true }

    /// "2026-12-17" in the reader's own time zone.
    static func dateKey(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func date(fromKey key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    mutating func start(plan: KhatmahPlan, pagesPerDay: Int, reminder: ReminderTime, now: Date = Date()) {
        settings = Settings(
            planId: plan,
            pagesPerDay: min(QuranIndex.pageCount, max(1, pagesPerDay)),
            reminderTime: reminder,
            startDate: settings?.startDate ?? ISO8601DateFormatter().string(from: now),
            active: true
        )
    }

    mutating func recordToday(pages: Int, now: Date = Date(), calendar: Calendar = .reading) {
        guard let settings, settings.active else { return }
        let key = Self.dateKey(now, calendar: calendar)
        let safePages = min(QuranIndex.pageCount, max(0, pages))
        history.removeAll { $0.dateKey == key }
        guard safePages > 0 else { return }
        history.append(Day(
            dateKey: key,
            pagesRead: safePages,
            completed: safePages >= settings.pagesPerDay,
            goalPages: settings.pagesPerDay
        ))
    }

    func summary(now: Date = Date(), calendar: Calendar = .reading) -> KhatmahSummary {
        var result = KhatmahSummary()
        let todayKey = Self.dateKey(now, calendar: calendar)
        let today = history.first { $0.dateKey == todayKey }
        result.totalPages = min(QuranIndex.pageCount, history.reduce(0) { $0 + $1.pagesRead })
        result.remainingPages = QuranIndex.pageCount - result.totalPages
        result.progress = Double(result.totalPages) / Double(QuranIndex.pageCount)
        result.readingDays = history.filter { $0.pagesRead > 0 }.count
        result.todayPages = today?.pagesRead ?? 0
        result.isTodayComplete = today?.completed ?? false
        result.dailyGoal = settings?.pagesPerDay ?? 0

        let completed = Set(history.filter(\.completed).map(\.dateKey))
        result.completedDays = completed.count
        result.longestStreak = Self.longestStreak(completed, calendar: calendar)
        result.currentStreak = Self.currentStreak(completed, now: now, calendar: calendar)

        if let settings, settings.active, settings.pagesPerDay > 0 {
            let days = (result.remainingPages + settings.pagesPerDay - 1) / settings.pagesPerDay
            // When today's portion is done, the rest starts tomorrow.
            let offset = result.isTodayComplete ? days : max(0, days - 1)
            result.expectedFinish = calendar.date(byAdding: .day, value: offset, to: now)
        }
        return result
    }

    private static func longestStreak(_ completed: Set<String>, calendar: Calendar) -> Int {
        var longest = 0
        var running = 0
        var previous: Date?
        for key in completed.sorted() {
            guard let date = date(fromKey: key, calendar: calendar) else { continue }
            let follows = previous.map { calendar.dateComponents([.day], from: $0, to: date).day == 1 } ?? false
            running = follows ? running + 1 : 1
            longest = max(longest, running)
            previous = date
        }
        return longest
    }

    /// A streak stays alive until the end of a day that has not been read yet.
    private static func currentStreak(_ completed: Set<String>, now: Date, calendar: Calendar) -> Int {
        func day(_ offset: Int) -> String? {
            calendar.date(byAdding: .day, value: -offset, to: now).map { dateKey($0, calendar: calendar) }
        }
        var offset = day(0).map(completed.contains) == true ? 0 : 1
        var streak = 0
        while let key = day(offset), completed.contains(key) {
            streak += 1
            offset += 1
        }
        return streak
    }

    /// Dates of the coming reminders. A day whose portion is complete is skipped.
    func reminderDates(count: Int, now: Date = Date(), calendar: Calendar = .reading) -> [Date] {
        guard let settings, settings.active else { return [] }
        let summary = summary(now: now, calendar: calendar)
        guard summary.remainingPages > 0 else { return [] }
        var dates: [Date] = []
        var offset = summary.isTodayComplete ? 1 : 0
        while dates.count < count, offset <= count + 1 {
            defer { offset += 1 }
            guard let day = calendar.date(byAdding: .day, value: offset, to: now),
                  let date = calendar.date(
                    bySettingHour: settings.reminderTime.hour,
                    minute: settings.reminderTime.minute,
                    second: 0,
                    of: day
                  ) else { continue }
            if date > now { dates.append(date) }
        }
        return dates
    }
}

extension Calendar {
    /// Day boundaries for the daily portion, independent of the calendar the
    /// device displays dates in.
    static var reading: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}
