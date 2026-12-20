import XCTest
@testable import FiscalOracleCore

final class ForecastOutcomeTests: XCTestCase {
    private let midnight = Date(timeIntervalSince1970: 0)
    private let utc = Calendar.fixedClock

    private func daily(seconds: TimeInterval = -1) -> ReceiptDocument {
        ReceiptDocument(
            createdAt: midnight.addingTimeInterval(seconds), kind: .regular, isDaily: true,
            shop: "Chance", cashier: "Ray", number: "1002", dateText: "31.12.1969",
            items: [ReceiptItem(displayName: "Tea", price: "0.00")], notices: [],
            total: "0.00", payment: nil, prediction: "Take a break.", footer: "Thanks!", language: .english
        )
    }

    func testLocalizedOutcomes() {
        let outcomes: [ForecastOutcome] = [.hit, .almost, .miss]
        XCTAssertEqual(outcomes.map { $0.title(language: .ukrainian) }, ["Збулося", "Майже", "Повз касу"])
        XCTAssertEqual(outcomes.map { $0.title(language: .english) }, ["Came true", "Almost", "Way off"])
        XCTAssertEqual(outcomes.map { $0.title(language: .russian) }, ["Сбылось", "Почти", "Мимо кассы"])
    }

    func testRareFutureReceiptUsesActualLocalMidnightNotFictionalDate() throws {
        var receipt = daily()
        receipt.kind = .future
        receipt.dateText = "01/01/2999"
        var west = utc
        west.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: -3600))
        XCTAssertFalse(receipt.canMarkForecast(at: midnight, calendar: west))
        XCTAssertTrue(receipt.canMarkForecast(at: midnight, calendar: utc))
        var profile = OracleProfile()
        profile.addToHistory(receipt)
        XCTAssertFalse(profile.setForecastOutcome(.hit, for: receipt.id, at: midnight, calendar: west))
        XCTAssertTrue(profile.setForecastOutcome(.hit, for: receipt.id, at: midnight, calendar: utc))
    }

    func testShortAndLongDaysBothUnlockAtNextMidnight() throws {
        var calendar = utc
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        for (month, day, hours) in [(3, 10, 23), (11, 3, 25)] {
            var receipt = daily()
            receipt.createdAt = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: month, day: day)))
            let next = receipt.createdAt.addingTimeInterval(TimeInterval(hours * 3600))
            XCTAssertFalse(receipt.canMarkForecast(at: next.addingTimeInterval(-1), calendar: calendar))
            XCTAssertTrue(receipt.canMarkForecast(at: next, calendar: calendar))
        }
    }

    func testMissingBonusAnswerTodayAndFutureCannotBeMarked() {
        var bonus = daily(), answer = daily()
        bonus.isDaily = false
        answer.registerAnswerID = "yes01" // Even an inconsistent legacy daily flag must not qualify.
        var profile = OracleProfile()
        profile.history = [bonus, answer, daily(seconds: 0), daily(seconds: 86_400)]
        let before = profile
        for id in before.history.map(\.id) + [UUID()] {
            XCTAssertFalse(profile.setForecastOutcome(.miss, for: id, at: midnight, calendar: utc))
        }
        XCTAssertEqual(profile, before)
    }

    func testEditsPersistByReceiptIDNotNumberAndDisappearWithHistory() throws {
        let suite = "ForecastOutcomeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = ProfileRepository(defaults: defaults)
        let older = daily(seconds: -86_401), newer = daily()
        XCTAssertEqual(older.number, newer.number)
        var profile = OracleProfile()
        profile.history = [newer, older]
        XCTAssertTrue(profile.setForecastOutcome(.hit, for: newer.id, at: midnight, calendar: utc))
        let edits: [ForecastOutcome?] = [.almost, .miss, nil]
        for outcome in edits {
            XCTAssertTrue(profile.setForecastOutcome(outcome, for: older.id, at: midnight, calendar: utc))
            repository.save(profile)
            profile = repository.load()
            XCTAssertEqual(profile.history.map(\.forecastOutcome), [.hit, outcome])
            XCTAssertFalse(profile.setForecastOutcome(outcome, for: older.id, at: midnight, calendar: utc))
        }
        profile.history.removeAll()
        repository.save(profile)
        XCTAssertEqual(repository.load(), OracleProfile())
    }

    func testStaleFavoriteAndCancellationUpdatesNeitherEraseNorRestoreAnOutcome() throws {
        var receipt = daily()
        var profile = OracleProfile()
        profile.addToHistory(receipt)
        XCTAssertTrue(profile.setForecastOutcome(.hit, for: receipt.id, at: midnight, calendar: utc))
        var marked = try XCTUnwrap(profile.history.first)
        receipt.isFavorite = true
        profile.updateReceipt(receipt)
        XCTAssertEqual(profile.history.first?.forecastOutcome, .hit)
        XCTAssertEqual(profile.history.first?.isFavorite, true)
        XCTAssertTrue(profile.setForecastOutcome(nil, for: receipt.id, at: midnight, calendar: utc))
        marked.canceledItemIDs = [receipt.items[0].id]
        profile.updateReceipt(marked)
        XCTAssertNil(profile.history.first?.forecastOutcome)
        XCTAssertEqual(profile.history.first?.canceledItemIDs, marked.canceledItemIDs)
    }

    func testLegacyAndUnknownOutcomesDoNotDiscardTheReceipt() throws {
        let receipt = daily()
        let legacy = try JSONEncoder().encode(receipt)
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: legacy) as? [String: Any])
        XCTAssertNil(fields["forecastOutcomeKey"])
        XCTAssertEqual(try JSONDecoder().decode(ReceiptDocument.self, from: legacy), receipt)
        for raw in ["hit", "almost", "miss", "future-outcome"] {
            fields["forecastOutcomeKey"] = raw
            let data = try JSONSerialization.data(withJSONObject: fields)
            let restored = try JSONDecoder().decode(ReceiptDocument.self, from: data)
            XCTAssertEqual(restored.forecastOutcome, ForecastOutcome(rawValue: raw))
            XCTAssertEqual(restored.plainText, receipt.plainText)
        }
    }

    func testOutcomeStaysOutOfExportsWidgetAndNextPrint() throws {
        let receipt = FateStore.bureau.issue(daily())
        var original = OracleProfile()
        original.addToHistory(receipt)
        original.lastDailyKey = ReceiptDates.dayKey(receipt.createdAt, calendar: utc)
        original.lastDailyReceiptID = receipt.id
        var marked = original
        XCTAssertTrue(marked.setForecastOutcome(.almost, for: receipt.id, at: midnight, calendar: utc))
        let saved = try XCTUnwrap(marked.history.first)
        XCTAssertEqual(saved.plainText, receipt.plainText)
        for selection in [ReceiptCardSelection.forecast, .item(receipt.items[0].id)] {
            XCTAssertEqual(saved.cardContent(for: selection), receipt.cardContent(for: selection))
        }
        XCTAssertEqual(marked.widgetSnapshot(at: receipt.createdAt, calendar: utc),
                       original.widgetSnapshot(at: receipt.createdAt, calendar: utc))
        let generator = ReceiptGenerator(content: try .load(language: .english), language: .english)
        var a = SeededOracleRandom(seed: 42), b = a
        let expected = generator.generate(daily: true, profile: &original, now: midnight, random: &a)
        let actual = generator.generate(daily: true, profile: &marked, now: midnight, random: &b)
        XCTAssertEqual(actual.plainText, expected.plainText)
        XCTAssertTrue(marked.setForecastOutcome(nil, for: receipt.id, at: midnight, calendar: utc))
        XCTAssertEqual(marked, original)
    }
}
