import XCTest
@testable import Bayan

final class CoreTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Riyadh") ?? .current
        return calendar
    }()

    private func date(_ day: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)) ?? Date()
    }

    func testIndexCoversTheWholeMushaf() {
        XCTAssertEqual(QuranIndex.surahs.count, 114)
        XCTAssertEqual(QuranIndex.surahs.reduce(0) { $0 + $1.verseCount }, QuranIndex.verseCount)
        XCTAssertEqual(QuranIndex.juzs.count, 30)
        XCTAssertEqual(QuranIndex.juzNumber(containing: VerseKey(surah: 2, ayah: 141)), 1)
        XCTAssertEqual(QuranIndex.juzNumber(containing: VerseKey(surah: 2, ayah: 142)), 2)
        XCTAssertEqual(QuranIndex.juzNumber(containing: VerseKey(surah: 114, ayah: 6)), 30)
    }

    func testVerseNavigationCrossesSurahs() {
        XCTAssertEqual(QuranIndex.verse(after: VerseKey(surah: 1, ayah: 7)), VerseKey(surah: 2, ayah: 1))
        XCTAssertEqual(QuranIndex.verse(before: VerseKey(surah: 2, ayah: 1)), VerseKey(surah: 1, ayah: 7))
        XCTAssertNil(QuranIndex.verse(after: VerseKey(surah: 114, ayah: 6)))
        XCTAssertNil(QuranIndex.verse(before: VerseKey(surah: 1, ayah: 1)))
    }

    func testVerseKeyParsing() {
        XCTAssertEqual(VerseKey("2:255"), VerseKey(surah: 2, ayah: 255))
        for invalid in ["", "2", "0:1", "115:1", "2:0", "a:b", "2:1:3"] { XCTAssertNil(VerseKey(invalid), invalid) }
    }

    func testDigitsAndNormalisation() {
        XCTAssertEqual(604.arabic, "٦٠٤")
        XCTAssertEqual("٢٥".parsedNumber, 25)
        XCTAssertNil("٢أ".parsedNumber)
        XCTAssertEqual(ArabicSearch.normalize("  ٱلرَّحْمَٰنِ   الرَّحِيمِ "), "الرحمن الرحيم")
        XCTAssertEqual(ArabicSearch.normalize("ءامنوا"), "امنوا")
        XCTAssertTrue(ArabicSearch.phrases(for: "الصلاه").contains("الصلوه"))
    }

    func testReciterURL() {
        XCTAssertEqual(
            Reciter.find("Alafasy_128kbps").audioURL(for: VerseKey(surah: 2, ayah: 5))?.absoluteString,
            "https://everyayah.com/data/Alafasy_128kbps/002005.mp3"
        )
        XCTAssertEqual(Reciter.find("unknown"), .default)
    }

    func testRepetition() {
        let verse = VerseKey(surah: 1, ayah: 7)
        var twice = PlaybackQueue(mode: .twice)
        XCTAssertEqual(twice.next(after: verse, continues: true), .replay)
        XCTAssertEqual(twice.next(after: verse, continues: true), .advance(VerseKey(surah: 2, ayah: 1)))
        var once = PlaybackQueue(mode: .off)
        XCTAssertEqual(once.next(after: verse, continues: false), .stop)
        var endless = PlaybackQueue(mode: .endless)
        for _ in 0..<20 { XCTAssertEqual(endless.next(after: verse, continues: true), .replay) }
    }

    func testKhatmahSummaryAndStreaks() {
        var state = KhatmahState()
        state.start(plan: .month, pagesPerDay: 20, reminder: .standard, now: date(10))
        for day in [10, 11, 12] { state.recordToday(pages: 20, now: date(day), calendar: calendar) }
        state.recordToday(pages: 5, now: date(14), calendar: calendar)

        let summary = state.summary(now: date(14), calendar: calendar)
        XCTAssertEqual(summary.totalPages, 65)
        XCTAssertEqual(summary.completedDays, 3)
        XCTAssertEqual(summary.longestStreak, 3)
        XCTAssertEqual(summary.currentStreak, 0)
        XCTAssertEqual(summary.todayPages, 5)
        XCTAssertFalse(summary.isTodayComplete)

        // Not yet read today: yesterday's streak is still alive.
        XCTAssertEqual(state.summary(now: date(13), calendar: calendar).currentStreak, 3)
    }

    func testReminders() {
        var state = KhatmahState()
        XCTAssertTrue(state.reminderDates(count: 5, now: date(10), calendar: calendar).isEmpty)
        state.start(plan: .custom, pagesPerDay: 3, reminder: ReminderTime(hour: 20, minute: 30), now: date(10))

        let morning = state.reminderDates(count: 5, now: date(10), calendar: calendar)
        XCTAssertEqual(morning.count, 5)
        XCTAssertEqual(morning.first.map { calendar.component(.day, from: $0) }, 10)

        let night = state.reminderDates(count: 5, now: date(10, hour: 22), calendar: calendar)
        XCTAssertEqual(night.first.map { calendar.component(.day, from: $0) }, 11)

        state.recordToday(pages: 3, now: date(10), calendar: calendar)
        let done = state.reminderDates(count: 5, now: date(10), calendar: calendar)
        XCTAssertEqual(done.first.map { calendar.component(.day, from: $0) }, 11)
    }

    func testReadsKhatmahSavedByPreviousVersion() throws {
        let json = """
        {"settings":{"planId":"threeMonths","pagesPerDay":7,"reminderTime":{"hour":20,"minute":0},
        "startDate":"2026-07-01T10:00:00.000Z","active":true},
        "history":[{"dateKey":"2026-07-01","pagesRead":7,"completed":true,"goalPages":7}],
        "scheduledReminderId":"abc","lastMotivationIndex":2,"lastCongratulationsDate":null}
        """
        let state = try JSONDecoder().decode(KhatmahState.self, from: Data(json.utf8))
        XCTAssertEqual(state.settings?.planId, .threeMonths)
        XCTAssertEqual(state.history.count, 1)
        XCTAssertEqual(try JSONDecoder().decode(KhatmahState.self, from: JSONEncoder().encode(state)), state)
    }

    func testSVGPath() {
        XCTAssertEqual(
            SVGPath.parse("M10 10h5v-5zM0 0q1 2 2 0t2 0"),
            [
                .move(CGPoint(x: 10, y: 10)), .line(CGPoint(x: 15, y: 10)), .line(CGPoint(x: 15, y: 5)), .close,
                .move(.zero), .quad(CGPoint(x: 2, y: 0), control: CGPoint(x: 1, y: 2)),
                .quad(CGPoint(x: 4, y: 0), control: CGPoint(x: 3, y: -2))
            ]
        )
        XCTAssertNil(SVGPath.parse("M1"))
    }

    func testLayoutJustifiesFullLinesAndCentresShortOnes() throws {
        let word = #"["a",2,5,0]"#
        let json = "[[0,0,0,[\(word),\(word)]],[0,0,0,[\(word)]]]"
        let page = try MushafPage(number: 3, json: Data(json.utf8))
        let layout = PageLayout(
            page: page, advances: [[8, 8], [2]], size: CGSize(width: 390, height: 700), mode: .fit
        )
        let full = layout.lines[0]
        XCTAssertEqual(full.words[0].maxX, full.frame.maxX, accuracy: 0.01)
        XCTAssertEqual(full.words[1].x, full.frame.minX, accuracy: 0.01)
        let short = layout.lines[1].words[0]
        XCTAssertEqual((short.x + short.maxX) / 2, layout.lines[1].frame.midX, accuracy: 0.01)
        let target = CGPoint(x: short.x + 1, y: layout.lines[1].frame.midY)
        XCTAssertEqual(layout.verse(at: target), VerseKey(surah: 2, ayah: 5))
    }
}
