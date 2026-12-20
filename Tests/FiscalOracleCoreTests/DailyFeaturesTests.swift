import XCTest
@testable import FiscalOracleCore

final class DailyFeaturesTests: XCTestCase {
    private let midnight = Date(timeIntervalSince1970: 0)
    private let utc = Calendar.fixedClock

    func testLegacySettingsDefaultToNineWithoutOptingIn() throws {
        let legacy = Data(#"{"vibrationEnabled":true,"showOffers":false,"reduceMotion":false,"printSpeed":"normal"}"#.utf8)
        let settings = try JSONDecoder().decode(TerminalSettings.self, from: legacy)
        XCTAssertFalse(settings.reminderEnabled)
        XCTAssertNil(ReminderPlan(settings: settings))
        XCTAssertEqual(settings.reminderTime.components, DateComponents(hour: 9, minute: 0))
        for invalid in [-1, 1440, Int.max] {
            XCTAssertEqual(ReminderTime(minutes: invalid).minutes, 540)
        }
    }

    func testPickerAndTriggerKeepOnlyTheChosenLocalHourAndMinute() {
        for (hour, minute) in [(0, 0), (2, 30), (9, 5), (23, 59)] {
            let time = ReminderTime(minutes: hour * 60 + minute)
            XCTAssertEqual(ReminderTime(pickerDate: time.pickerDate), time)
            XCTAssertEqual(time.components, DateComponents(hour: hour, minute: minute))
        }
    }

    func testReminderPlanUsesSavedTimeAndCurrentLanguageUntilOptOut() throws {
        var settings = TerminalSettings()
        settings.reminderTime = ReminderTime(minutes: 0)
        settings.reminderEnabled = true
        for (language, title, prefix) in [(AppLanguage.english, "Daily receipt", "Open"),
                                         (.ukrainian, "Чек дня", "Зазирніть"),
                                         (.russian, "Чек дня", "Загляните")] {
            settings.selectedLanguage = language
            let saved = try JSONDecoder().decode(TerminalSettings.self, from: JSONEncoder().encode(settings))
            let plan = try XCTUnwrap(ReminderPlan(settings: saved))
            XCTAssertEqual(plan.time.minutes, 0)
            XCTAssertEqual(plan.title, title)
            XCTAssertTrue(plan.body.hasPrefix(prefix))
        }
        settings.reminderEnabled = false
        XCTAssertNil(ReminderPlan(settings: settings))
        XCTAssertEqual(settings.reminderTime.minutes, 0)
    }

    private func profileWithBonus() -> OracleProfile {
        var profile = OracleProfile()
        let generator = ReceiptGenerator(content: .fallback(for: .ukrainian), language: .ukrainian)
        var random = SeededOracleRandom(seed: 37)
        let daily = generator.generate(daily: true, profile: &profile, now: midnight, random: &random)
        profile.addToHistory(daily)
        profile.lastDailyKey = "1970-01-01"
        profile.lastDailyReceiptID = daily.id
        var bonus = generator.generate(daily: false, profile: &profile, now: midnight, random: &random)
        bonus.prediction = "Bonus only"
        profile.addToHistory(bonus)
        return profile
    }

    func testWidgetSharesOnlyTheOriginalDailyForecastAndDisplayContext() throws {
        var profile = profileWithBonus()
        profile.settings.selectedLanguage = .english
        profile.settings.reminderEnabled = true
        let before = profile
        let snapshot = profile.widgetSnapshot(at: midnight, calendar: utc)
        XCTAssertEqual(snapshot.language, .english)
        XCTAssertEqual(snapshot.dayKey, "1970-01-01")
        XCTAssertEqual(snapshot.prediction, profile.history.last?.prediction)
        let data = try JSONEncoder().encode(snapshot)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(Set(json.keys), ["language", "dayKey", "prediction"])
        XCTAssertEqual(try JSONDecoder().decode(WidgetSnapshot.self, from: data), snapshot)
        XCTAssertEqual(profile, before)
    }

    func testWidgetNeverSubstitutesAnotherReceiptWhenDailyIsUnavailable() {
        var profile = profileWithBonus()
        let dailyID = profile.lastDailyReceiptID
        for id in [nil, UUID(), profile.history.first?.id] {
            profile.lastDailyReceiptID = id
            XCTAssertEqual(profile.widgetSnapshot(at: midnight, calendar: utc), .empty)
        }
        profile.lastDailyReceiptID = dailyID
        profile.history.removeAll()
        XCTAssertEqual(profile.widgetSnapshot(at: midnight, calendar: utc), .empty)
    }

    func testWidgetChecksLocalDateBothWhenPublishingAndWhenReading() throws {
        let profile = profileWithBonus()
        let snapshot = profile.widgetSnapshot(at: midnight, calendar: utc)
        var west = utc
        west.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: -3600))
        XCTAssertNotNil(snapshot.prediction(on: midnight, calendar: utc))
        XCTAssertNil(snapshot.prediction(on: midnight, calendar: west))
        XCTAssertEqual(profile.widgetSnapshot(at: midnight, calendar: west), .empty)
        let tomorrow = midnight.addingTimeInterval(86_400)
        XCTAssertNil(snapshot.prediction(on: tomorrow, calendar: utc))
        XCTAssertEqual(profile.widgetSnapshot(at: tomorrow, calendar: utc), .empty)
    }

    func testWidgetExpiresAtLocalMidnightAcrossDaylightSavingChanges() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        for (month, day, hours) in [(3, 10, 23), (11, 3, 25)] {
            let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: month, day: day)))
            let next = WidgetSnapshot.nextMidnight(after: start.addingTimeInterval(60), calendar: calendar)
            XCTAssertEqual(next.timeIntervalSince(start), TimeInterval(hours * 3600))
        }
    }
}
