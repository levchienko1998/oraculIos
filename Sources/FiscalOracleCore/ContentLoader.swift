import Foundation

public enum ContentLoadError: Error, LocalizedError {
    case missing(String)

    public var errorDescription: String? {
        switch self {
        case let .missing(file): "Не найден файл контента: \(file)"
        }
    }
}

public enum FiscalOracleResources {
    public static var bundle: Bundle {
        #if SWIFT_PACKAGE
        .module
        #else
        .main
        #endif
    }
}

public extension ReceiptContent {
    static func load(
        language: AppLanguage = .russian,
        from bundle: Bundle = FiscalOracleResources.bundle
    ) throws -> ReceiptContent {
        struct ThemesFile: Decodable { let themes: [ContentTheme] }
        let subdirectory: String
        switch language {
        case .russian: subdirectory = "Content"
        case .english: subdirectory = "Content/en"
        case .ukrainian: subdirectory = "Content/uk"
        }

        func decode<T: Decodable>(_ type: T.Type, _ file: String) throws -> T {
            guard let url = bundle.url(forResource: file, withExtension: "json", subdirectory: subdirectory) else {
                throw ContentLoadError.missing("\(file).json")
            }
            return try JSONDecoder().decode(type, from: Data(contentsOf: url))
        }

        return ReceiptContent(
            shops: try decode([String].self, "shops"),
            cashiers: try decode([String].self, "cashiers"),
            items: try decode(ToneBuckets.self, "items_by_tone"),
            moods: try decode([String].self, "moods"),
            predictions: try decode(ToneBuckets.self, "predictions_by_tone"),
            themes: try decode(ThemesFile.self, "themes").themes,
            rareNotes: try decode([String].self, "rare_notes"),
            paymentDeclinedPredictions: try decode([String].self, "rare_payment_declined_predictions"),
            fateRefundPredictions: try decode([String].self, "rare_fate_refund_predictions"),
            futurePredictions: try decode([String].self, "rare_future_predictions"),
            serviceDocumentPredictions: try decode([String].self, "rare_service_document_predictions"),
            classifiedPredictions: try decode([String].self, "rare_classified_predictions"),
            registerAnswers: (try? decode([RegisterAnswer].self, "ask_register")) ?? [],
            newYear: try? decode(NewYearContent.self, "new_year")
        )
    }
}
