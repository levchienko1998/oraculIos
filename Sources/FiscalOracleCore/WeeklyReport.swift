import Foundation

/// A read-only summary. The preview and sharing code never receive receipt contents.
public struct WeeklyReport: Equatable {
    public let start: Date
    public let endExclusive: Date
    private let timeZone: TimeZone
    public let receiptDays: Int
    public private(set) var bonuses = 0
    public private(set) var anomalies = 0
    public private(set) var hits = 0
    public private(set) var almost = 0
    public private(set) var misses = 0

    public var isEmpty: Bool { receiptDays == 0 && bonuses == 0 && anomalies == 0 }
    public var hasMarks: Bool { hits + almost + misses > 0 }

    public init(receipts: [ReceiptDocument], containing date: Date, calendar: Calendar = .current, asOf now: Date = Date()) {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        local.firstWeekday = 2 // Monday, even when the device uses Sunday.
        timeZone = local.timeZone
        let week = local.dateInterval(of: .weekOfYear, for: date)!
        start = week.start
        endExclusive = week.end
        let today = local.startOfDay(for: now)
        var days: Set<Date> = []
        for receipt in receipts {
            // A date printed by the future checkout is fictional. Use the actual instant.
            guard !receipt.isRegisterAnswer, let date = receipt.issueDate(in: local),
                  date >= week.start, date < week.end else { continue }
            // A clock or time-zone change can put an archived document ahead of today.
            let issued = local.startOfDay(for: date)
            guard issued <= today else { continue }
            if receipt.kind.isRare { anomalies += 1 }
            if receipt.androidOriginal?.role == .unknown { continue }
            if !receipt.isDaily {
                bonuses += 1
                continue
            }
            days.insert(issued)
            guard issued < today else { continue }
            switch receipt.forecastOutcome {
            case .hit: hits += 1
            case .almost: almost += 1
            case .miss: misses += 1
            case nil: break
            }
        }
        receiptDays = days.count
    }

    public func dateRange(language: AppLanguage) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: language.localeIdentifier)
        format.timeZone = timeZone
        format.dateFormat = language == .english ? "MM/dd/yyyy" : "dd.MM.yyyy"
        return format.string(from: start) + " – " + format.string(from: endExclusive.addingTimeInterval(-1))
    }

    public func totals(language: AppLanguage) -> [(label: String, value: Int)] {
        [
            (language.text(russian: "Дней с чеком", english: "Days with a receipt", ukrainian: "Днів із чеком"), receiptDays),
            (language.text(russian: "Бонусные чеки", english: "Bonus receipts", ukrainian: "Бонусні чеки"), bonuses),
            (language.text(russian: "Аномалии", english: "Anomalies", ukrainian: "Аномалії"), anomalies)
        ]
    }

    public func marks(language: AppLanguage) -> [(label: String, value: Int)] {
        [
            (ForecastOutcome.hit.title(language: language), hits),
            (ForecastOutcome.almost.title(language: language), almost),
            (ForecastOutcome.miss.title(language: language), misses)
        ]
    }

    public func message(language: AppLanguage) -> String? {
        if isEmpty {
            return language.text(russian: "На этой неделе чеков нет", english: "No receipts this week", ukrainian: "Цього тижня чеків немає")
        }
        if !hasMarks {
            return language.text(russian: "Пока нет отметок", english: "No marks yet", ukrainian: "Ще немає відміток")
        }
        return nil
    }

    public func shareText(language: AppLanguage) -> String {
        var lines = [language.weeklyReportTitle, dateRange(language: language)]
        lines += totals(language: language).map { "\($0.label): \($0.value)" }
        if let message = message(language: language) {
            lines.append(message)
        } else {
            lines.append(language.outcomeQuestion)
            lines += marks(language: language).map { "\($0.label): \($0.value)" }
        }
        return lines.joined(separator: "\n")
    }
}

public extension AppLanguage {
    var shiftCloseTitle: String {
        text(russian: "Закрытие смены", english: "Shift close", ukrainian: "Закриття зміни")
    }

    var weeklyReportTitle: String {
        text(russian: "Недельный Z-отчёт", english: "Weekly Z-report", ukrainian: "Тижневий Z-звіт")
    }

    var outcomeQuestion: String {
        text(russian: "Сбылось?", english: "Did it come true?", ukrainian: "Збулося?")
    }
}
