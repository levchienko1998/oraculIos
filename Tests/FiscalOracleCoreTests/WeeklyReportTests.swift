import XCTest
@testable import FiscalOracleCore

final class WeeklyReportTests: XCTestCase {
    private let utc = Calendar.fixedClock
    private let monday = Date(timeIntervalSince1970: 1_735_516_800) // 2024-12-30 00:00 UTC

    private func receipt(_ date: Date, daily: Bool = true, kind: ReceiptKind = .regular) -> ReceiptDocument {
        ReceiptDocument(
            createdAt: date, kind: kind, isDaily: daily, shop: "Private shop", cashier: "Private cashier",
            number: "9847", dateText: "01/01/2999", items: [ReceiptItem(displayName: "Private item", price: "0")],
            notices: ["Private notice"], total: "Private total", payment: nil,
            prediction: "Private forecast", footer: "Private footer", language: .english
        )
    }

    func testNewYearWeekAlwaysRunsFromMondayThroughSunday() {
        let next = monday.addingTimeInterval(7 * 86_400)
        let sunday = next.addingTimeInterval(-1)
        let receipts = [
            receipt(monday.addingTimeInterval(-1)), receipt(monday),
            receipt(sunday), receipt(next, daily: false, kind: .future)
        ]
        for firstDay in [1, 2, 7] {
            var calendar = utc
            calendar.firstWeekday = firstDay
            let report = WeeklyReport(receipts: receipts, containing: sunday, calendar: calendar)
            XCTAssertEqual(report.start, monday)
            XCTAssertEqual(report.endExclusive, next)
            XCTAssertEqual(report.receiptDays, 2)
            XCTAssertEqual(report.bonuses, 0)
            XCTAssertEqual(report.anomalies, 0)
            XCTAssertEqual(report, WeeklyReport(receipts: receipts, containing: monday, calendar: calendar))
            for language in AppLanguage.allCases {
                let range = report.dateRange(language: language)
                XCTAssertTrue(range.contains("2024") && range.contains("2025"))
            }
        }
    }

    func testLocalMidnightsSurviveShortAndLongDaylightSavingWeeks() throws {
        var calendar = utc
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        for (month, day, hours) in [(3, 4, 167), (10, 28, 169)] {
            let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: month, day: day)))
            let end = start.addingTimeInterval(TimeInterval(hours * 3600))
            let receipts = [receipt(start), receipt(end.addingTimeInterval(-1)), receipt(end)]
            let report = WeeklyReport(receipts: receipts, containing: end.addingTimeInterval(-1), calendar: calendar)
            XCTAssertEqual(report.start, start)
            XCTAssertEqual(report.endExclusive, end)
            XCTAssertEqual(report.receiptDays, 2)
        }
    }

    func testDaysUseLocalIssuanceNotPrintedDatesAndRareBonusesCountTwice() throws {
        var calendar = utc
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: -5 * 3600))
        // Monday 01:00 and 23:00 local fall on different UTC dates.
        let receipts = [
            receipt(monday.addingTimeInterval(6 * 3600), kind: .future),
            receipt(monday.addingTimeInterval(28 * 3600)),
            receipt(monday.addingTimeInterval(72 * 3600), daily: false),
            receipt(monday.addingTimeInterval(96 * 3600), daily: false, kind: .classified)
        ]
        let report = WeeklyReport(receipts: receipts, containing: receipts[0].createdAt, calendar: calendar)
        XCTAssertEqual(report.receiptDays, 1)
        XCTAssertEqual(report.bonuses, 2)
        XCTAssertEqual(report.anomalies, 2)
        XCTAssertFalse(report.hasMarks)
        XCTAssertEqual(report.misses, 0)
    }

    func testEmptyWeekIgnoresRegisterAnswersButNotBonuses() {
        let empty = WeeklyReport(receipts: [], containing: monday, calendar: utc)
        XCTAssertTrue(empty.isEmpty)
        XCTAssertFalse(empty.hasMarks)
        var answer = receipt(monday, daily: false)
        answer.registerAnswerID = "yes01"
        let ignored = [answer, receipt(monday.addingTimeInterval(-1), kind: .future)]
        XCTAssertEqual(WeeklyReport(receipts: ignored, containing: monday, calendar: utc), empty)
        let bonus = WeeklyReport(receipts: [receipt(monday, daily: false)], containing: monday, calendar: utc)
        XCTAssertFalse(bonus.isEmpty)
        XCTAssertEqual(bonus.receiptDays, 0)
        XCTAssertEqual(bonus.bonuses, 1)
    }

    func testCurrentWeekStopsAtTodayAndOnlyShowsEarlierMarks() {
        var profile = OracleProfile()
        let daily = receipt(monday)
        let tomorrow = monday.addingTimeInterval(86_400)
        profile.history = [daily, receipt(tomorrow, daily: false, kind: .future)]
        XCTAssertTrue(profile.setForecastOutcome(.hit, for: daily.id, at: tomorrow, calendar: utc))
        let before = WeeklyReport(receipts: profile.history, containing: monday, calendar: utc, asOf: monday)
        XCTAssertEqual(before.receiptDays, 1)
        XCTAssertFalse(before.hasMarks)
        XCTAssertEqual(before.bonuses, 0)
        XCTAssertEqual(before.anomalies, 0)
        let after = WeeklyReport(receipts: profile.history, containing: monday, calendar: utc, asOf: tomorrow)
        XCTAssertEqual(after.hits, 1)
        XCTAssertEqual(after.bonuses, 1)
        XCTAssertEqual(after.anomalies, 1)
    }

    func testOnlyMarkedDailyReceiptsInsideWeekContributeToDistribution() {
        var profile = OracleProfile()
        let marks: [ForecastOutcome?] = [.hit, .almost, .miss, .almost, nil, .miss, .miss, .hit]
        let later = monday.addingTimeInterval(10 * 86_400)
        for (index, mark) in marks.enumerated() {
            let daily = receipt(monday.addingTimeInterval(TimeInterval(index * 86_400)), kind: index == 0 ? .future : .regular)
            profile.addToHistory(daily)
            if let mark {
                XCTAssertTrue(profile.setForecastOutcome(mark, for: daily.id, at: later, calendar: utc))
            }
        }
        // Inconsistent imported metadata must not turn bonuses or answers into marked days.
        var bonus = profile.history[0]
        bonus.id = UUID()
        bonus.createdAt = monday
        bonus.isDaily = false
        var answer = bonus
        answer.id = UUID()
        answer.registerAnswerID = "later03"
        let report = WeeklyReport(receipts: profile.history + [bonus, answer], containing: monday, calendar: utc)
        XCTAssertEqual(report.receiptDays, 7)
        XCTAssertEqual(report.bonuses, 1)
        XCTAssertTrue(report.hasMarks)
        XCTAssertEqual([report.hits, report.almost, report.misses], [1, 2, 3])
    }

    func testShareTextIsLocalizedAndContainsOnlySummaryData() {
        let daily = receipt(monday)
        let report = WeeklyReport(receipts: [daily], containing: monday, calendar: utc)
        let texts = AppLanguage.allCases.map { report.shareText(language: $0) }
        XCTAssertEqual(Set(texts).count, AppLanguage.allCases.count)
        for text in texts {
            XCTAssertTrue(text.contains("2024") && text.contains("2025"))
            for secret in ["Private", daily.number, daily.dateText, daily.id.uuidString] {
                XCTAssertFalse(text.localizedCaseInsensitiveContains(secret))
            }
        }
    }
}
