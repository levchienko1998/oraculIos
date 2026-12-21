import Foundation

public enum ReceiptShareFormat: String, CaseIterable, Identifiable {
    case receipt
    case square
    case story

    public var id: String { rawValue }
    public static let pixelWidth = 1080

    public var pixelHeight: Int? {
        switch self {
        case .receipt: nil
        case .square: 1080
        case .story: 1920
        }
    }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .receipt: language.text(russian: "Чек", english: "Receipt", ukrainian: "Чек")
        case .square: language.text(russian: "Квадрат", english: "Square", ukrainian: "Квадрат")
        case .story: language.text(russian: "Сторис", english: "Story", ukrainian: "Сторіс")
        }
    }
}

public enum ReceiptCardSelection: Hashable {
    case forecast
    case item(UUID)
}

public struct ReceiptCardContent: Equatable {
    public let storeImprint: FateStoreImprint?
    public let brand: String
    public let label: String
    public let text: String
    public let receiptNumber: String
    public let typeLabel: String
    public let shareText: String
    public let disclaimer: String?
    public let isCanceled: Bool
}

public extension ReceiptDocument {
    func cardContent(for selection: ReceiptCardSelection) -> ReceiptCardContent? {
        let language = receiptLanguage
        let label: String
        let text: String
        let isCanceled: Bool
        switch selection {
        case .forecast:
            label = predictionLabel
            text = prediction
            isCanceled = false
        case .item(let id):
            guard let item = items.first(where: { $0.id == id }) else { return nil }
            isCanceled = canceledItemIDs.contains(id)
            label = isCanceled
                ? language.text(russian: "ОТМЕНЕНО", english: "CANCELED", ukrainian: "СКАСОВАНО")
                : language.text(russian: "ПОЗИЦИЯ", english: "ITEM", ukrainian: "ПОЗИЦІЯ")
            text = item.displayName
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }

        let numberLabel = language.text(russian: "ЧЕК N", english: "RECEIPT No.", ukrainian: "ЧЕК №")
        let disclaimer = isRegisterAnswer ? footer : nil
        let quote = isCanceled ? "[\(label)] \(text)" : text
        return ReceiptCardContent(
            storeImprint: storeImprint,
            brand: storeImprint?.title ?? language.text(russian: "ФИСКАЛЬНЫЙ ОРАКУЛ", english: "FISCAL ORACLE", ukrainian: "ФІСКАЛЬНИЙ ОРАКУЛ"),
            label: label,
            text: text,
            receiptNumber: "\(numberLabel) \(number)",
            typeLabel: isWishReceipt ? shop.uppercased() : typeLabel,
            shareText: [quote, disclaimer].compactMap { $0 }.joined(separator: "\n"),
            disclaimer: disclaimer,
            isCanceled: isCanceled
        )
    }
}
