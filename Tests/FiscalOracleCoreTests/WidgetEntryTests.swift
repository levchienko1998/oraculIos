import XCTest
@testable import FiscalOracleCore

final class WidgetEntryTests: XCTestCase {
    func testLocalDateBelongsToThePrintedForecastAndExpiresWithIt() throws {
        var calendar = Calendar.fixedClock
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 7200))
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 17, hour: 1)))
        let midnight = WidgetSnapshot.nextMidnight(after: date, calendar: calendar)
        for language in AppLanguage.allCases {
            let snapshot = WidgetSnapshot(language: language, dayKey: "2026-03-17", prediction: "Добрий знак.")
            let today = WidgetSnapshot.Entry(date: date, snapshot: snapshot, calendar: calendar)
            XCTAssertEqual(today.dateLabel, language == .english ? "03/17" : "17.03")
            XCTAssertEqual(today.prediction, "Добрий знак.")

            let tomorrow = WidgetSnapshot.Entry(date: midnight, snapshot: snapshot, calendar: calendar)
            XCTAssertNil(tomorrow.dateLabel)
            XCTAssertNil(tomorrow.prediction)
            XCTAssertEqual(tomorrow.language, language)
        }
    }

    func testMissingOrBlankForecastDoesNotDisplayADate() {
        let date = Date(timeIntervalSince1970: 0)
        for prediction in [nil, "", " \n\t"] {
            let snapshot = WidgetSnapshot(language: .ukrainian, dayKey: "1970-01-01", prediction: prediction)
            let entry = WidgetSnapshot.Entry(date: date, snapshot: snapshot, calendar: .fixedClock)
            XCTAssertNil(entry.prediction)
            XCTAssertNil(entry.dateLabel)
        }
    }
}
