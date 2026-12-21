import Foundation

/// A printed receipt keeps its original words, even after a language or store change.
public struct FateStoreImprint: Codable, Equatable {
    let storeKey: String
    public let title: String
    public let stamp: String
    public let farewell: String

    public var store: FateStore { FateStore(rawValue: storeKey) ?? .classic }
}

public enum FateStore: String, CaseIterable, Identifiable, Sendable {
    case classic, hope, bureau, night, newYear

    public var id: String { rawValue }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .classic:
            language.text(russian: "Классический", english: "Classic", ukrainian: "Класичний")
        case .hope:
            language.text(russian: "Киоск надежды", english: "Hope Kiosk", ukrainian: "Кіоск надії")
        case .bureau:
            language.text(russian: "Бюро странных решений", english: "Bureau of Odd Decisions", ukrainian: "Бюро дивних рішень")
        case .night:
            language.text(russian: "Круглосуточный отдел случайностей", english: "24/7 Department of Chance", ukrainian: "Цілодобовий відділ випадковостей")
        case .newYear:
            language.text(russian: "Новогодняя лавка", english: "New Year Shop", ukrainian: "Новорічна крамниця")
        }
    }

    // Apply only after generation: store selection must not advance the random sequence.
    func issue(_ document: ReceiptDocument) -> ReceiptDocument {
        let language = document.receiptLanguage
        let cashiers: [String]
        let stamp: String
        let farewell: String
        switch self {
        case .classic:
            return document
        case .hope:
            cashiers = [
                language.text(russian: "Лучик", english: "Ray", ukrainian: "Промінь"),
                language.text(russian: "Тепло", english: "Warmth", ukrainian: "Тепло"),
                language.text(russian: "Весна", english: "Spring", ukrainian: "Весна")
            ]
            stamp = language.text(russian: "+ H-01 · ВЕРЮ В ТЕБЯ +", english: "+ H-01 · I BELIEVE IN YOU +", ukrainian: "+ H-01 · ВІРЮ В ТЕБЕ +")
            farewell = language.text(russian: "Сдачу надеждой оставь себе.", english: "Keep the change in hope.", ukrainian: "Решту надії залиш собі.")
        case .bureau:
            cashiers = [
                language.text(russian: "Инспектор Пауза", english: "Inspector Pause", ukrainian: "Інспектор Пауза"),
                language.text(russian: "Мистер План Б", english: "Mr. Plan B", ukrainian: "Пан План Б"),
                language.text(russian: "Архивариус", english: "Archivist", ukrainian: "Архіваріус")
            ]
            stamp = language.text(russian: "[ B-02 · СОГЛАСОВАНО ]", english: "[ B-02 · APPROVED ]", ukrainian: "[ B-02 · ПОГОДЖЕНО ]")
            farewell = language.text(russian: "Второй экземпляр забрала судьба.", english: "Fate kept the second copy.", ukrainian: "Другий примірник забрала доля.")
        case .night:
            cashiers = [
                language.text(russian: "Полночь", english: "Midnight", ukrainian: "Північ"),
                language.text(russian: "Неон", english: "Neon", ukrainian: "Неон"),
                language.text(russian: "Ночная смена", english: "Night Shift", ukrainian: "Нічна зміна")
            ]
            stamp = "* N-03 · 24/7 *"
            farewell = language.text(russian: "Заходи в любое время. Мы не спим.", english: "Come by anytime. We never sleep.", ukrainian: "Заходь будь-коли. Ми не спимо.")
        case .newYear:
            cashiers = [
                language.text(russian: "Мандаринка", english: "Clementine", ukrainian: "Мандаринка"),
                language.text(russian: "Снежок", english: "Snowball", ukrainian: "Сніжок"),
                language.text(russian: "Пан Гирлянда", english: "Mr. Twinkle", ukrainian: "Пан Гірлянда")
            ]
            stamp = language.text(russian: "* Y-04 · С НОВЫМ ГОДОМ *", english: "* Y-04 · HAPPY NEW YEAR *", ukrainian: "* Y-04 · З НОВИМ РОКОМ *")
            farewell = language.text(russian: "Сдача — горсть конфетти.", english: "Your change is a handful of confetti.", ukrainian: "Решта — жменя конфеті.")
        }
        var receipt = document
        let number = UInt(document.number) ?? 0
        receipt.cashier = cashiers[Int(number % UInt(cashiers.count))]
        receipt.storeImprint = FateStoreImprint(
            storeKey: rawValue, title: title(language: language), stamp: stamp, farewell: farewell
        )
        return receipt
    }

    /// A fixed example, independent of the profile, daily quota and generator.
    public func preview(language: AppLanguage) -> ReceiptDocument {
        let sampleID = UUID(uuidString: "00000000-0000-0000-0000-000000001002")!
        let seasonal = self == .newYear ? NewYearContent.fallback(language) : nil
        let item = ReceiptItem(
            id: sampleID,
            displayName: seasonal?.items.first ?? language.text(russian: "Минута для себя", english: "A minute for yourself", ukrainian: "Хвилинка для себе"),
            price: "0.00"
        )
        return issue(ReceiptDocument(
            id: sampleID, createdAt: Date(timeIntervalSince1970: 0), kind: .regular, isDaily: false,
            shop: language.text(russian: "ОБРАЗЕЦ", english: "SAMPLE", ukrainian: "ЗРАЗОК"),
            cashier: language.text(russian: "Случай", english: "Chance", ukrainian: "Випадок"),
            number: "1002", dateText: "—", items: [item], notices: [], total: "0.00", payment: nil,
            prediction: seasonal?.wishes.first ?? language.text(
                russian: "Небольшой шаг сегодня тоже считается.", english: "A small step today still counts.",
                ukrainian: "Маленький крок сьогодні теж рахується."
            ),
            footer: language.text(
                russian: "Спасибо, что выбрали случайность.", english: "Thank you for choosing chance.",
                ukrainian: "Дякуємо, що обрали випадковість."
            ),
            language: language
        ))
    }
}
