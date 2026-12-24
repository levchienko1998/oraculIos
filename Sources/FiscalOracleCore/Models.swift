import Foundation

public enum Tone: String, Codable, CaseIterable {
    case positive
    case neutral
    case negative
}

public struct ToneBuckets: Codable, Equatable {
    public var positive: [String]
    public var neutral: [String]
    public var negative: [String]

    public init(positive: [String] = [], neutral: [String] = [], negative: [String] = []) {
        self.positive = positive
        self.neutral = neutral
        self.negative = negative
    }

    public var all: [String] { positive + neutral + negative }
    public var isEmpty: Bool { all.isEmpty }

    public subscript(tone: Tone) -> [String] {
        switch tone {
        case .positive: positive
        case .neutral: neutral
        case .negative: negative
        }
    }

    public func tone(of value: String) -> Tone? {
        Tone.allCases.first { self[$0].contains(value) }
    }
}

public struct ContentTheme: Codable, Equatable, Identifiable {
    public var key: String
    public var items: ToneBuckets
    public var predictions: ToneBuckets

    public var id: String { key }

    public init(key: String, items: ToneBuckets, predictions: ToneBuckets) {
        self.key = key
        self.items = items
        self.predictions = predictions
    }
}

public struct ReceiptContent: Equatable {
    public var shops: [String]
    public var cashiers: [String]
    public var items: ToneBuckets
    public var moods: [String]
    public var predictions: ToneBuckets
    public var themes: [ContentTheme]
    public var rareNotes: [String]
    public var paymentDeclinedPredictions: [String]
    public var fateRefundPredictions: [String]
    public var futurePredictions: [String]
    public var serviceDocumentPredictions: [String]
    public var classifiedPredictions: [String]
    var registerAnswers: [RegisterAnswer] = []
    var newYear: NewYearContent?

    public static let fallback = ReceiptContent(
        shops: ["Киоск случайностей", "Касса жизненных мелочей"],
        cashiers: ["Вселенная", "Дежурная вероятность"],
        items: ToneBuckets(
            positive: ["Маленькая победа", "Запас доброты", "Контрольный вдох"],
            neutral: ["Неловкий разговор", "Почти план", "Кофе как жизненная опора"],
            negative: ["Пакет сомнений", "Скидка на драму", "Внутренний дедлайн"]
        ),
        moods: ["терпимо", "почти нормально", "сомнительно"],
        predictions: ToneBuckets(
            positive: ["Сегодня у тебя получится сделать один честный шаг вперед."],
            neutral: ["Не ищи знак. Ты уже держишь чек."],
            negative: ["Не покупай тревогу оптом. Сегодня достаточно одной мысли за раз."]
        ),
        themes: [],
        rareNotes: ["РЕДКИЙ ЧЕК: касса моргнула первой."],
        paymentDeclinedPredictions: ["Лишняя тревога сегодня не пройдет авторизацию."],
        fateRefundPredictions: ["Одна старая тревога будет возвращена поставщику."],
        futurePredictions: ["Будущее просит не делать выводы на пустой батарее."],
        serviceDocumentPredictions: ["Факт движения вперед принят к сведению."],
        classifiedPredictions: ["Главное уже известно. Остальное пока под грифом."]
    )

    public static let fallbackEnglish = ReceiptContent(
        shops: ["Kiosk of Coincidences", "Everyday Wonders Checkout"],
        cashiers: ["The Universe", "Probability on Duty"],
        items: ToneBuckets(
            positive: ["Small victory", "Reserve of kindness", "Steady breath"],
            neutral: ["Awkward conversation", "Almost a plan", "Coffee as life support"],
            negative: ["Bag of doubts", "Discount drama", "Internal deadline"]
        ),
        moods: ["acceptable", "almost normal", "questionable"],
        predictions: ToneBuckets(
            positive: ["Today you will manage one honest step forward."],
            neutral: ["Do not look for a sign. You are already holding the receipt."],
            negative: ["Do not buy anxiety in bulk. One thought at a time is enough today."]
        ),
        themes: [],
        rareNotes: ["RARE RECEIPT: the register blinked first."],
        paymentDeclinedPredictions: ["Unnecessary anxiety will not be authorized today."],
        fateRefundPredictions: ["One old worry will be returned to the supplier."],
        futurePredictions: ["The future asks you not to decide anything on an empty battery."],
        serviceDocumentPredictions: ["Forward movement has been officially acknowledged."],
        classifiedPredictions: ["The important part is known. Everything else remains classified."]
    )

    public static let fallbackUkrainian = ReceiptContent(
        shops: ["Кіоск випадковостей", "Каса життєвих дрібниць"],
        cashiers: ["Всесвіт", "Чергова ймовірність"],
        items: ToneBuckets(
            positive: ["Маленька перемога", "Запас доброти", "Контрольний вдих"],
            neutral: ["Незручна розмова", "Майже план", "Кава як життєва опора"],
            negative: ["Пакет сумнівів", "Знижка на драму", "Внутрішній дедлайн"]
        ),
        moods: ["терпимо", "майже нормально", "сумнівно"],
        predictions: ToneBuckets(
            positive: ["Сьогодні тобі вдасться зробити один чесний крок уперед."],
            neutral: ["Не шукай знак. Ти вже тримаєш чек."],
            negative: ["Не купуй тривогу гуртом. Сьогодні достатньо однієї думки за раз."]
        ),
        themes: [],
        rareNotes: ["РІДКІСНИЙ ЧЕК: каса моргнула першою."],
        paymentDeclinedPredictions: ["Зайва тривога сьогодні не пройде авторизацію."],
        fateRefundPredictions: ["Одну давню тривогу буде повернуто постачальнику."],
        futurePredictions: ["Майбутнє просить не робити висновків із розрядженою батареєю."],
        serviceDocumentPredictions: ["Факт руху вперед узято до відома."],
        classifiedPredictions: ["Головне вже відомо. Решта поки засекречена."]
    )

    public static func fallback(for language: AppLanguage) -> ReceiptContent {
        switch language {
        case .russian: .fallback
        case .english: .fallbackEnglish
        case .ukrainian: .fallbackUkrainian
        }
    }

    public func theme(containing item: String) -> ContentTheme? {
        let canonical = item
            .replacingOccurrences(of: "Скидка: ", with: "")
            .replacingOccurrences(of: "Discount: ", with: "")
            .replacingOccurrences(of: "Знижка: ", with: "")
        return themes.first { $0.items.all.contains(canonical) }
    }

    public func tone(ofPrediction prediction: String) -> Tone? {
        if let tone = predictions.tone(of: prediction) { return tone }
        for theme in themes {
            if let tone = theme.predictions.tone(of: prediction) { return tone }
        }
        return nil
    }
}

public enum ReceiptKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case regular
    case paymentDeclined
    case fateRefund
    case future
    case serviceDocument
    case classified

    public var id: String { rawValue }
    public var isRare: Bool { self != .regular }

    public static var rareCases: [ReceiptKind] {
        allCases.filter(\.isRare)
    }

    public func checkType(language: AppLanguage) -> String {
        switch self {
        case .regular: ""
        case .paymentDeclined: language.text(russian: "ОТКЛОНЕНО", english: "DECLINED", ukrainian: "ВІДХИЛЕНО")
        case .fateRefund: language.text(russian: "ВОЗВРАТ", english: "REFUND", ukrainian: "ПОВЕРНЕННЯ")
        case .future: language.text(russian: "БУДУЩЕЕ", english: "FUTURE", ukrainian: "МАЙБУТНЄ")
        case .serviceDocument: language.text(russian: "АКТ", english: "REPORT", ukrainian: "АКТ")
        case .classified: language.text(russian: "НЕ ДЛЯ ВАС", english: "NOT FOR YOU", ukrainian: "НЕ ДЛЯ ВАС")
        }
    }

    public var checkType: String { checkType(language: .russian) }

    public var anomalyCode: String {
        guard let index = Self.rareCases.firstIndex(of: self) else { return "" }
        return String(format: "A-%02d", index + 1)
    }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .regular: language.text(russian: "Обычный чек", english: "Regular receipt", ukrainian: "Звичайний чек")
        case .paymentDeclined: language.text(russian: "Оплата отклонена", english: "Payment declined", ukrainian: "Оплату відхилено")
        case .fateRefund: language.text(russian: "Возврат судьбы", english: "Fate refund", ukrainian: "Повернення долі")
        case .future: language.text(russian: "Чек из будущего", english: "Receipt from the future", ukrainian: "Чек із майбутнього")
        case .serviceDocument: language.text(russian: "Служебный документ", english: "Service document", ukrainian: "Службовий документ")
        case .classified: language.text(russian: "Документ не для вас", english: "Document not for you", ukrainian: "Документ не для вас")
        }
    }

    public var title: String { title(language: .russian) }
}

public struct ReceiptItem: Codable, Equatable, Identifiable {
    public var id: UUID
    public var displayName: String
    public var canonicalName: String
    public var price: String

    public init(id: UUID = UUID(), displayName: String, canonicalName: String? = nil, price: String) {
        self.id = id
        self.displayName = displayName
        self.canonicalName = canonicalName ?? displayName
            .replacingOccurrences(of: "Скидка: ", with: "")
            .replacingOccurrences(of: "Discount: ", with: "")
            .replacingOccurrences(of: "Знижка: ", with: "")
        self.price = price
    }

    public var receiptLine: String {
        let shortName = String(displayName.prefix(25))
        let padding = String(repeating: " ", count: max(1, 26 - shortName.count))
        return "1 x \(shortName)\(padding)\(price)"
    }
}

public enum ForecastOutcome: String, CaseIterable, Codable {
    case hit, almost, miss

    public func title(language: AppLanguage) -> String {
        switch self {
        case .hit: language.text(russian: "Сбылось", english: "Came true", ukrainian: "Збулося")
        case .almost: language.text(russian: "Почти", english: "Almost", ukrainian: "Майже")
        case .miss: language.text(russian: "Мимо кассы", english: "Way off", ukrainian: "Повз касу")
        }
    }
}

public struct ReceiptDocument: Codable, Equatable, Identifiable {
    public var id: UUID
    public var createdAt: Date
    public var kind: ReceiptKind
    public var isDaily: Bool
    public var shop: String
    public var cashier: String
    public var number: String
    public var dateText: String
    public var items: [ReceiptItem]
    public var notices: [String]
    public var total: String
    public var payment: String?
    public var prediction: String
    public var footer: String
    public var language: AppLanguage?
    public var favorite: Bool?
    public var cancellationIDs: [UUID]?
    // Absent on older receipts. The answer itself lives in prediction, never the question.
    public internal(set) var registerAnswerID: String?
    public internal(set) var storeImprint: FateStoreImprint?
    // Optional archive metadata, never part of the printed lines. Keep unknown keys readable.
    var forecastOutcomeKey: String?
    // Only Android text receipts need a verbatim copy and a map back to printed item lines.
    var androidOriginal: AndroidOriginal?
    // Keep a source day that differs from the local day after a time-zone change.
    var transferredDay: String?

    public var isRegisterAnswer: Bool { registerAnswerID != nil || androidOriginal?.role == .answer }

    public var forecastOutcome: ForecastOutcome? {
        forecastOutcomeKey.flatMap(ForecastOutcome.init(rawValue:))
    }

    public func canMarkForecast(at now: Date = Date(), calendar: Calendar = .current) -> Bool {
        // A future checkout prints a fictional date; eligibility follows actual issuance.
        guard isDaily, !isRegisterAnswer, !prediction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let issued = issueDate(in: calendar) else { return false }
        return issued < calendar.startOfDay(for: now)
    }

    public init(
        id: UUID = UUID(),
        createdAt: Date,
        kind: ReceiptKind,
        isDaily: Bool,
        shop: String,
        cashier: String,
        number: String,
        dateText: String,
        items: [ReceiptItem],
        notices: [String],
        total: String,
        payment: String?,
        prediction: String,
        footer: String,
        language: AppLanguage = .russian,
        isFavorite: Bool = false,
        canceledItemIDs: Set<UUID> = []
    ) {
        self.id = id
        self.createdAt = createdAt
        self.kind = kind
        self.isDaily = isDaily
        self.shop = shop
        self.cashier = cashier
        self.number = number
        self.dateText = dateText
        self.items = items
        self.notices = notices
        self.total = total
        self.payment = payment
        self.prediction = prediction
        self.footer = footer
        self.language = language
        self.favorite = isFavorite ? true : nil
        self.cancellationIDs = canceledItemIDs.isEmpty
            ? nil
            : canceledItemIDs.sorted { $0.uuidString < $1.uuidString }
    }

    public var receiptLanguage: AppLanguage { language ?? .russian }

    public var isFavorite: Bool {
        get { favorite ?? false }
        set { favorite = newValue ? true : nil }
    }

    public var canceledItemIDs: Set<UUID> {
        get { Set(cancellationIDs ?? []) }
        set {
            cancellationIDs = newValue.isEmpty
                ? nil
                : newValue.sorted { $0.uuidString < $1.uuidString }
        }
    }

    public func isCanceledLine(at index: Int) -> Bool {
        let itemIndex: Int
        if let androidOriginal {
            guard let offset = androidOriginal.itemLines.firstIndex(of: index) else { return false }
            itemIndex = offset
        } else {
            itemIndex = index - 6
        }
        guard items.indices.contains(itemIndex) else { return false }
        return canceledItemIDs.contains(items[itemIndex].id)
    }

    public var typeLabel: String {
        if isRegisterAnswer { return receiptLanguage.answerLabel }
        if kind.isRare { return kind.checkType(language: receiptLanguage) }
        if androidOriginal?.role == .unknown { return "—" }
        return isDaily
            ? receiptLanguage.text(russian: "ДЕНЬ", english: "DAILY", ukrainian: "ДЕНЬ")
            : receiptLanguage.text(russian: "БОНУС", english: "BONUS", ukrainian: "БОНУС")
    }

    public var predictionLabel: String {
        isRegisterAnswer ? receiptLanguage.answerLabel :
            receiptLanguage.text(russian: "ПРЕДСКАЗАНИЕ", english: "FORECAST", ukrainian: "ПЕРЕДБАЧЕННЯ")
    }

    public var textLines: [String] {
        if let androidOriginal { return androidOriginal.text.components(separatedBy: "\n") }
        let language = receiptLanguage
        var lines = [
            storeImprint?.title ?? language.text(russian: "ООО \"Случайность и Партнеры\"", english: "CHANCE & PARTNERS LLC", ukrainian: "ТОВ \"Випадковість і Партнери\""),
            shop,
            "\(language.text(russian: "Кассир", english: "Cashier", ukrainian: "Касир")): \(cashier)",
            "\(language.text(russian: "ЧЕК N", english: "RECEIPT No.", ukrainian: "ЧЕК №")) \(number) / \(typeLabel)",
            "\(language.text(russian: "Дата", english: "Date", ukrainian: "Дата")): \(dateText)",
            "------------------------------"
        ]
        if !isRegisterAnswer {
            lines.append(contentsOf: items.map(\.receiptLine))
            lines.append("------------------------------")
            lines.append(contentsOf: notices)
            lines.append("\(language.text(russian: "ИТОГО", english: "TOTAL", ukrainian: "РАЗОМ")): \(total)")
            if let payment {
                lines.append("\(language.text(russian: "ОПЛАТА", english: "PAYMENT", ukrainian: "ОПЛАТА")): \(payment)")
            }
            lines.append("")
        }
        lines.append(predictionLabel + ":")
        lines.append(prediction)
        lines.append("")
        lines.append(footer)
        if let storeImprint {
            lines.append(storeImprint.stamp)
            lines.append(storeImprint.farewell)
        }
        return lines
    }

    public var plainText: String {
        let canceledLabel = receiptLanguage.text(russian: "[ОТМЕНЕНО]", english: "[CANCELED]", ukrainian: "[СКАСОВАНО]")
        return textLines.enumerated().map { index, line in
            isCanceledLine(at: index) ? "\(canceledLabel) \(line)" : line
        }.joined(separator: "\n")
    }
}

public enum PrintSpeed: String, Codable, CaseIterable, Identifiable {
    case slow
    case normal
    case instant

    public var id: String { rawValue }
    public var title: String {
        title(language: .russian)
    }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .slow: language.text(russian: "МЕДЛЕННО", english: "SLOW", ukrainian: "ПОВІЛЬНО")
        case .normal: language.text(russian: "ОБЫЧНО", english: "NORMAL", ukrainian: "ЗВИЧАЙНО")
        case .instant: language.text(russian: "СРАЗУ", english: "INSTANT", ukrainian: "ОДРАЗУ")
        }
    }
}

public enum ReceiptTheme: String, CaseIterable, Identifiable {
    case automatic, daily, gaming, office, school, student

    public var id: String { rawValue }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .automatic: language.text(russian: "Авто", english: "Auto", ukrainian: "Авто")
        case .daily: language.text(russian: "Тема дня", english: "Theme of the day", ukrainian: "Тема дня")
        case .gaming: language.text(russian: "Игры", english: "Gaming", ukrainian: "Ігри")
        case .office: language.text(russian: "Офис", english: "Office", ukrainian: "Офіс")
        case .school: language.text(russian: "Школа", english: "School", ukrainian: "Школа")
        case .student: language.text(russian: "Студенчество", english: "Student life", ukrainian: "Студентство")
        }
    }

    public func resolved(at date: Date, timeZone: TimeZone = .current) -> ReceiptTheme? {
        switch self {
        case .automatic: return nil
        case .daily:
            // Same civil-day index on both platforms, even on 23- or 25-hour days.
            let rotation: [ReceiptTheme] = [.gaming, .office, .school, .student]
            let localSeconds = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
            let day = Int(floor(localSeconds / 86_400))
            return rotation[(day % rotation.count + rotation.count) % rotation.count]
        default: return self
        }
    }
}

public struct TerminalSettings: Codable, Equatable {
    public var vibrationEnabled = true
    public var showOffers = true
    // Read older profiles without losing their instant printing preference.
    var reduceMotion = false
    public var printSpeed: PrintSpeed = .normal
    public var language: AppLanguage?
    public var printerSound: Bool?
    private var receiptThemeKey: String?
    private var fateStoreKey: String?
    var dismissedNewYearSeason: Int?
    private var supportMode: Bool?
    private var dailyReminderEnabled: Bool?
    private var dailyReminderMinutes: Int?
    private(set) var widgetStyle: WidgetAppearance?

    var widgetAppearance: WidgetAppearance {
        get { widgetStyle ?? WidgetAppearance() }
        set { widgetStyle = newValue == WidgetAppearance() ? nil : newValue }
    }

    public init() {}

    public var selectedLanguage: AppLanguage {
        get { language ?? AppLanguage.systemLanguage() }
        set { language = newValue }
    }

    public var printerSoundEnabled: Bool {
        get { printerSound ?? false }
        set { printerSound = newValue }
    }

    public var receiptTheme: ReceiptTheme {
        get { receiptThemeKey.flatMap(ReceiptTheme.init(rawValue:)) ?? .automatic }
        set { receiptThemeKey = newValue == .automatic ? nil : newValue.rawValue }
    }

    public var fateStore: FateStore {
        get { store(at: Date()) }
        set { fateStoreKey = newValue.rawValue }
    }

    public func store(at date: Date, calendar: Calendar = .current) -> FateStore {
        if let fateStoreKey { return FateStore(rawValue: fateStoreKey) ?? .classic }
        guard let season = NewYearSeason.id(at: date, calendar: calendar),
              dismissedNewYearSeason != season else { return .classic }
        return .newYear
    }

    public var usesSeasonalStore: Bool {
        guard fateStoreKey == nil else { return false }
        guard let season = NewYearSeason.id() else { return true }
        return dismissedNewYearSeason != season
    }

    public mutating func useSeasonalStore() {
        fateStoreKey = nil
        dismissedNewYearSeason = nil
    }

    public var supportModeEnabled: Bool {
        get { supportMode ?? false }
        set { supportMode = newValue ? true : nil }
    }

    public var reminderEnabled: Bool {
        get { dailyReminderEnabled ?? false }
        set { dailyReminderEnabled = newValue ? true : nil }
    }

    public var reminderTime: ReminderTime {
        get { ReminderTime(minutes: dailyReminderMinutes ?? ReminderTime.defaultMinutes) }
        set { dailyReminderMinutes = newValue.minutes }
    }

    public func shouldAnimatePrinting(systemReduceMotion: Bool) -> Bool {
        !systemReduceMotion && printSpeed != .instant
    }

    public func shouldPlayPrinterSound(isApplicationActive: Bool) -> Bool {
        printerSoundEnabled && isApplicationActive
    }
}

public enum PrinterInteraction {
    public static func isHorizontal(horizontal: Double, vertical: Double) -> Bool {
        abs(horizontal) > abs(vertical) * 1.5
    }

    public static func shouldTear(horizontal: Double, vertical: Double, isPrinting: Bool) -> Bool {
        !isPrinting && abs(horizontal) >= 90 && isHorizontal(horizontal: horizontal, vertical: vertical)
    }
}

public struct AnomalyProgress: Codable, Equatable {
    public var count: Int
    public var lastDate: String

    public init(count: Int = 0, lastDate: String = "") {
        self.count = count
        self.lastDate = lastDate
    }
}

public struct OracleProfile: Codable, Equatable {
    private struct Roll: Codable, Equatable {
        let day: String
        let receiptID: UUID
    }

    public var settings = TerminalSettings()
    public var history: [ReceiptDocument] = []
    public var lastDailyKey: String?
    public var lastDailyReceiptID: UUID?
    // Local printer position only. Never infer it from the order of the imported archive.
    private var bonusOnRoll: Roll?
    public var recentItems: [String] = []
    public var returnedItems: [String] = []
    public var likedItems: [String] = []
    public var recentThemes: [String] = []
    public var recentPredictions: [String] = []
    var recentWishes: [String]?
    public var recentRareKinds: [String] = []
    public var recentRarePredictions: [String: [String]] = [:]
    public var dailyReceiptCount = 0
    public var extraReceiptCount = 0
    public var rareReceiptCount = 0
    public var shareCount = 0
    public var rareShareCount = 0
    public var generatedToneCounts: [String: Int] = [:]
    public var sharedToneCounts: [String: Int] = [:]
    public var themeScores: [String: Int] = [:]
    public var anomalies: [String: AnomalyProgress] = [:]
    // The badge is optional in older profiles. An unfamiliar ID must not invalidate the archive.
    private var anomalyBadgeID: String?

    public init() {}

    public mutating func remember(
        _ value: String,
        at keyPath: WritableKeyPath<OracleProfile, [String]>,
        limit: Int
    ) {
        guard !value.isEmpty, limit > 0 else { return }
        var values = self[keyPath: keyPath]
        values.removeAll { $0 == value }
        values.insert(value, at: 0)
        self[keyPath: keyPath] = Array(values.prefix(limit))
    }

    mutating func recordPrint(_ receipt: ReceiptDocument) {
        let day = ReceiptDates.dayKey(receipt.createdAt)
        if receipt.isDaily {
            lastDailyKey = day
            lastDailyReceiptID = receipt.id
            bonusOnRoll = nil
        } else {
            bonusOnRoll = Roll(day: day, receiptID: receipt.id)
        }
        addToHistory(receipt)
    }

    func lastPrintedReceipt(for day: String) -> ReceiptDocument? {
        if let roll = bonusOnRoll, roll.day == day,
           let receipt = history.first(where: { $0.id == roll.receiptID }) {
            return receipt
        }
        return dailyReceipt(for: day)
    }

    mutating func detachPaper() {
        bonusOnRoll = nil
    }

    public mutating func addToHistory(_ receipt: ReceiptDocument) {
        if history.contains(where: { $0.id == receipt.id }) {
            updateReceipt(receipt)
        } else {
            history.insert(receipt, at: 0)
        }
    }

    public mutating func updateReceipt(_ receipt: ReceiptDocument) {
        guard let index = history.firstIndex(where: { $0.id == receipt.id }) else { return }
        // The terminal can still hold a copy from before the last archive edit.
        var updated = receipt
        updated.forecastOutcomeKey = history[index].forecastOutcomeKey
        history[index] = updated
    }

    @discardableResult
    public mutating func setForecastOutcome(
        _ outcome: ForecastOutcome?, for receiptID: UUID, at now: Date = Date(), calendar: Calendar = .current
    ) -> Bool {
        guard let index = history.firstIndex(where: { $0.id == receiptID }),
              history[index].canMarkForecast(at: now, calendar: calendar),
              history[index].forecastOutcome != outcome else { return false }
        history[index].forecastOutcomeKey = outcome?.rawValue
        return true
    }

    public mutating func toggleFavorite(receiptID: UUID) {
        guard let index = history.firstIndex(where: { $0.id == receiptID }) else { return }
        history[index].isFavorite.toggle()
    }

    public func archiveReceipts(
        query: String = "",
        favoritesOnly: Bool = false,
        rareOnly: Bool = false
    ) -> [ReceiptDocument] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return history.filter { receipt in
            guard !favoritesOnly || receipt.isFavorite,
                  !rareOnly || receipt.kind.isRare else { return false }
            guard !trimmedQuery.isEmpty else { return true }
            let fields = [
                receipt.number,
                receipt.shop,
                receipt.cashier,
                receipt.prediction,
                receipt.dateText,
                receipt.issueDay ?? "",
                receipt.kind.rawValue,
                receipt.typeLabel,
                receipt.plainText
            ] + receipt.items.flatMap { [$0.displayName, $0.canonicalName] }
                + AppLanguage.allCases.flatMap {
                    receipt.isRegisterAnswer ? [$0.answerLabel, $0.askRegisterTitle]
                        : [receipt.kind.title(language: $0), receipt.kind.checkType(language: $0)]
                }
            return fields.contains {
                $0.range(of: trimmedQuery, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    public func anomaly(for kind: ReceiptKind) -> AnomalyProgress {
        anomalies[kind.rawValue] ?? AnomalyProgress()
    }

    public var discoveredAnomalyCount: Int {
        ReceiptKind.rareCases.filter(isDiscovered).count
    }

    private func isDiscovered(_ kind: ReceiptKind) -> Bool {
        kind.isRare && anomaly(for: kind).count > 0
    }

    public var activeAnomalyBadge: ReceiptKind? {
        guard let anomalyBadgeID, let kind = ReceiptKind(rawValue: anomalyBadgeID),
              isDiscovered(kind) else { return nil }
        return kind
    }

    @discardableResult
    public mutating func setAnomalyBadge(_ kind: ReceiptKind?) -> Bool {
        if let kind, !isDiscovered(kind) { return false }
        anomalyBadgeID = kind?.rawValue
        return true
    }

    public func latestReceipt(for kind: ReceiptKind) -> ReceiptDocument? {
        guard kind.isRare else { return nil }
        return history.first { $0.kind == kind }
    }

    public mutating func clearAnomalyCollection() {
        anomalies = [:]
        rareReceiptCount = 0
        anomalyBadgeID = nil
    }

    // The generator already counts discoveries. Archived receipts are a lower bound,
    // not additional finds: older versions kept only the last 25 documents.
    mutating func reconcileAnomalyCollection() {
        var seen = Set<UUID>()
        var counts: [ReceiptKind: Int] = [:]
        for receipt in history where receipt.kind.isRare {
            guard seen.insert(receipt.id).inserted else { continue }
            let kind = receipt.kind
            counts[kind, default: 0] += 1
            if counts[kind] == 1 && anomaly(for: kind).lastDate.isEmpty {
                // History is newest first; the date printed by the future checkout is fictional.
                anomalies[kind.rawValue, default: AnomalyProgress()].lastDate =
                    receipt.androidOriginal == nil
                        ? ReceiptDates.receiptDate(receipt.createdAt, language: receipt.receiptLanguage)
                        : receipt.issueDay ?? ""
            }
        }
        for (kind, count) in counts where count > anomaly(for: kind).count {
            anomalies[kind.rawValue, default: AnomalyProgress()].count = count
        }
        rareReceiptCount = max(rareReceiptCount, seen.count)
        if let anomalyBadgeID, let kind = ReceiptKind(rawValue: anomalyBadgeID), !isDiscovered(kind) {
            self.anomalyBadgeID = nil
        }
    }
}

public struct ReceiptOffer: Equatable, Identifiable {
    public var id = UUID()
    public var displayName: String
    public var canonicalName: String
    public var themeKey: String
    public var discountPercent: Int

    public init(displayName: String, canonicalName: String, themeKey: String, discountPercent: Int) {
        self.displayName = displayName
        self.canonicalName = canonicalName
        self.themeKey = themeKey
        self.discountPercent = discountPercent
    }
}
