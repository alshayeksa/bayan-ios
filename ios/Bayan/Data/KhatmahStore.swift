import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class KhatmahStore {
    static let file = JSONFile<KhatmahState>(name: "khatmah.json")

    private(set) var state: KhatmahState
    private(set) var summary: KhatmahSummary
    /// True when the reader refused notifications, so reminders cannot arrive.
    private(set) var remindersBlocked = false

    init() {
        let saved = Self.file.load() ?? KhatmahState()
        state = saved
        summary = saved.summary()
    }

    func save(plan: KhatmahPlan, pagesPerDay: Int, reminder: ReminderTime) {
        state.start(plan: plan, pagesPerDay: pagesPerDay, reminder: reminder)
        commit()
        Task { await refreshReminders(askingPermission: true) }
    }

    /// Returns true when this entry completes today's portion for the first time.
    @discardableResult
    func recordToday(pages: Int) -> Bool {
        state.recordToday(pages: pages)
        let today = KhatmahState.dateKey(Date(), calendar: .reading)
        let completedNow = state.summary().isTodayComplete && state.lastCongratulationsDate != today
        if completedNow { state.lastCongratulationsDate = today }
        commit()
        Task { await refreshReminders(askingPermission: false) }
        return completedNow
    }

    func cancel() {
        state = KhatmahState()
        commit()
        Task { await refreshReminders(askingPermission: false) }
    }

    /// Recomputes day-dependent figures; call when the app becomes active.
    func refresh() {
        summary = state.summary()
        Task { await refreshReminders(askingPermission: false) }
    }

    private func commit() {
        summary = state.summary()
        Self.file.save(state)
    }

    // MARK: - Reminders

    private static let messages = [
        "وردك اليوم ينتظرك 🤍 افتح المصحف وابدأ بخطوة يسيرة.",
        "صفحات قليلة اليوم تقرّبك كثيرًا من ختمتك المباركة.",
        "لا تؤجل وردك، دقائق اليوم تبني إنجازًا عظيمًا.",
        "اجعل هذا الوقت نصيبًا للقرآن، فالبركة تبدأ من هنا.",
        "كل صفحة تقرؤها اليوم نورٌ ورفعة، أكمل وردك 🌿"
    ]

    /// Schedules the next weeks one by one, so a day already completed can be
    /// left out and the wording changes from day to day.
    private func refreshReminders(askingPermission: Bool) async {
        let center = UNUserNotificationCenter.current()
        // The app sends no other notifications; this also clears the one the
        // previous version may have left scheduled.
        center.removeAllPendingNotificationRequests()
        guard state.isActive else {
            remindersBlocked = false
            return
        }

        if askingPermission {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        let status = await center.notificationSettings().authorizationStatus
        remindersBlocked = status == .denied
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        for date in state.reminderDates(count: 30) {
            let content = UNMutableNotificationContent()
            content.title = "تذكير ورد الختمة"
            let day = Calendar.reading.ordinality(of: .day, in: .era, for: date) ?? 0
            content.body = Self.messages[day % Self.messages.count]
            content.sound = .default
            let parts = Calendar.reading.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let request = UNNotificationRequest(
                identifier: "khatmah-" + KhatmahState.dateKey(date, calendar: .reading),
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            )
            try? await center.add(request)
        }
    }
}
