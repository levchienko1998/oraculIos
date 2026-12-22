import XCTest
import UserNotifications
@testable import FiscalOracleCore

final class ReminderRequestTests: XCTestCase {
    private func plan(language: AppLanguage = .ukrainian, minutes: Int = 0) throws -> ReminderPlan {
        var settings = TerminalSettings()
        settings.reminderEnabled = true
        settings.selectedLanguage = language
        settings.reminderTime = ReminderTime(minutes: minutes)
        return try XCTUnwrap(ReminderPlan(settings: settings))
    }

    func testPreviewIsImmediateLocalizedAndLeavesDailyRequestIntact() throws {
        for (language, title) in [(AppLanguage.ukrainian, "Тестове сповіщення"),
                                  (.english, "Test notification"),
                                  (.russian, "Проверочное уведомление")] {
            let plan = try plan(language: language)
            let daily = plan.request(test: false)
            let preview = plan.request(test: true)
            XCTAssertNil(preview.trigger)
            XCTAssertNotEqual(preview.identifier, daily.identifier)
            XCTAssertEqual(preview.content.title, title)
            XCTAssertEqual(preview.content.body, daily.content.body)
            XCTAssertNotNil(preview.content.sound)
            XCTAssertFalse(plan.matchesDailyRequest(preview))
            XCTAssertTrue(plan.matchesDailyRequest(daily))
        }
    }

    func testLaterTimeOrLanguageChangeReplacesTheSameDailySlot() throws {
        let morning = try plan(minutes: 9 * 60)
        let evening = try plan(minutes: 19 * 60 + 15)
        let english = try plan(language: .english, minutes: morning.time.minutes)
        let pending = morning.request(test: false)
        XCTAssertEqual(pending.identifier, "fiscal-oracle.daily")
        XCTAssertTrue(morning.matchesDailyRequest(pending))
        for changed in [evening, english] {
            XCTAssertFalse(changed.matchesDailyRequest(pending))
            XCTAssertEqual(changed.request(test: false).identifier, pending.identifier)
        }
    }

    func testNextDateUsesTheSameRepeatingLocalTriggerAsTheStatus() throws {
        let plan = try plan(minutes: 9 * 60 + 5)
        let request = plan.request(test: false)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents, DateComponents(hour: 9, minute: 5))
        XCTAssertEqual(trigger.dateComponents, plan.dailyTrigger.dateComponents)
        let now = Date()
        let next = try XCTUnwrap(trigger.nextTriggerDate())
        XCTAssertGreaterThan(next, now)
        XCTAssertEqual(Calendar.current.dateComponents([.hour, .minute], from: next), plan.time.components)
    }
}
