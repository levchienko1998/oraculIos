import Foundation
import UserNotifications

/// Wall-clock time, not an absolute date or an interval of 24 hours.
public struct ReminderTime: Equatable {
    static let defaultMinutes = 9 * 60
    public let minutes: Int

    public init(minutes: Int) {
        self.minutes = (0..<1440).contains(minutes) ? minutes : Self.defaultMinutes
    }

    public var components: DateComponents {
        DateComponents(hour: minutes / 60, minute: minutes % 60)
    }

    // Use a fixed reference day for the picker so even a skipped DST hour is selectable.
    var pickerDate: Date {
        Date(timeIntervalSinceReferenceDate: TimeInterval(minutes * 60))
    }

    init(pickerDate: Date) {
        let parts = Calendar.fixedClock.dateComponents([.hour, .minute], from: pickerDate)
        self.init(minutes: (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
    }
}

extension Calendar {
    static var fixedClock: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
}

struct ReminderPlan: Equatable {
    static let dailyID = "fiscal-oracle.daily"
    static let testID = "fiscal-oracle.daily.test"

    let time: ReminderTime
    let title: String
    let testTitle: String
    let body: String

    init?(settings: TerminalSettings) {
        guard settings.reminderEnabled else { return nil }
        time = settings.reminderTime
        let language = settings.selectedLanguage
        title = language.text(russian: "Чек дня", english: "Daily receipt", ukrainian: "Чек дня")
        testTitle = language.text(
            russian: "Проверочное уведомление",
            english: "Test notification",
            ukrainian: "Тестове сповіщення"
        )
        body = language.text(
            russian: "Загляните в кассу за сегодняшним предсказанием.",
            english: "Open the register for today’s prediction.",
            ukrainian: "Зазирніть до каси за сьогоднішнім передбаченням."
        )
    }

    var dailyTrigger: UNCalendarNotificationTrigger {
        UNCalendarNotificationTrigger(dateMatching: time.components, repeats: true)
    }

    /// A nil trigger delivers the test immediately, without replacing the daily request.
    func request(test: Bool) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = test ? testTitle : title
        content.body = body
        content.sound = .default
        return UNNotificationRequest(
            identifier: test ? Self.testID : Self.dailyID,
            content: content,
            trigger: test ? nil : dailyTrigger
        )
    }

    func matchesDailyRequest(_ request: UNNotificationRequest) -> Bool {
        guard request.identifier == Self.dailyID,
              let trigger = request.trigger as? UNCalendarNotificationTrigger else { return false }
        return trigger.repeats && trigger.dateComponents == time.components
            && request.content.title == title && request.content.body == body
            && request.content.sound != nil
    }
}

extension OracleProfile {
    func dailyReceipt(for dayKey: String) -> ReceiptDocument? {
        guard lastDailyKey == dayKey, let id = lastDailyReceiptID else { return nil }
        return history.first { $0.id == id && $0.isDaily }
    }

    func widgetSnapshot(at date: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        let today = ReceiptDates.dayKey(date, calendar: calendar)
        let receipt = dailyReceipt(for: today)
        return WidgetSnapshot(
            language: settings.language,
            dayKey: receipt == nil ? nil : today,
            prediction: receipt?.prediction,
            appearance: settings.widgetStyle
        )
    }
}
