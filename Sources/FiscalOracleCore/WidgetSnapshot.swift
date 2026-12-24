import Foundation

struct WidgetAppearance: Codable, Equatable {
    enum Palette: String, CaseIterable {
        case classic, graphite, ivory, lavender
    }

    static let opacitySteps = [0, 25, 50, 75, 100]
    private var paletteKey: String?
    private var opacityPercent: Int?

    // Persist only overrides. Unknown palette keys from a newer version must
    // not make the user's entire profile undecodable.
    var palette: Palette {
        get { paletteKey.flatMap(Palette.init(rawValue:)) ?? .classic }
        set { paletteKey = newValue == .classic ? nil : newValue.rawValue }
    }

    var opacity: Int {
        get {
            guard let opacityPercent, Self.opacitySteps.contains(opacityPercent) else { return 100 }
            return opacityPercent
        }
        set { opacityPercent = newValue == 100 || !Self.opacitySteps.contains(newValue) ? nil : newValue }
    }
}

/// The extension never needs access to the archive, preferences or personalization.
struct WidgetSnapshot: Codable, Equatable {
    static let kind = "DailyOracle"
    static let appGroup = "group.com.fiscaloracle.app"
    static let dailyURL = URL(string: "fiscaloracle://daily")!
    static let empty = WidgetSnapshot(language: nil, dayKey: nil, prediction: nil)

    let language: AppLanguage?
    let dayKey: String?
    let prediction: String?
    var appearance: WidgetAppearance?

    func prediction(on date: Date, calendar: Calendar = .current) -> String? {
        guard dayKey == ReceiptDates.dayKey(date, calendar: calendar),
              let prediction, !prediction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return prediction
    }

    // Resolve both values in the same local day when creating a timeline entry.
    // A delayed widget refresh must not relabel an old forecast with a new date.
    struct Entry {
        let date: Date
        let language: AppLanguage
        let appearance: WidgetAppearance
        let prediction: String?
        let dateLabel: String?

        init(date: Date, snapshot: WidgetSnapshot, calendar: Calendar = .current) {
            self.date = date
            language = snapshot.language ?? .systemLanguage()
            appearance = snapshot.appearance ?? WidgetAppearance()
            prediction = snapshot.prediction(on: date, calendar: calendar)
            guard prediction != nil else {
                dateLabel = nil
                return
            }
            let day = calendar.component(.day, from: date)
            let month = calendar.component(.month, from: date)
            dateLabel = language == .english
                ? String(format: "%02d/%02d", month, day)
                : String(format: "%02d.%02d", day, month)
        }
    }

    static func nextMidnight(after date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .day, for: date)!.end
    }

    #if os(iOS)
    private static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("daily-widget.json")
    }

    static func load() -> WidgetSnapshot? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    func saveIfChanged() -> Bool {
        guard let file = Self.file, self != Self.load() else { return false }
        do {
            try JSONEncoder().encode(self).write(to: file, options: .atomic)
            return true
        } catch {
            return false
        }
    }
    #endif
}
