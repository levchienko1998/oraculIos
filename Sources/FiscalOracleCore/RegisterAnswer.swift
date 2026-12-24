import Foundation

extension AppLanguage {
    var askRegisterTitle: String {
        text(russian: "Спроси кассу", english: "Ask the register", ukrainian: "Запитай касу")
    }

    var answerLabel: String {
        text(russian: "ОТВЕТ", english: "ANSWER", ukrainian: "ВІДПОВІДЬ")
    }

    var answerDisclaimer: String {
        text(russian: "Это шутка, а не совет.", english: "Just a joke, not advice.", ukrainian: "Це жарт, а не порада.")
    }
}

struct RegisterAnswer: Decodable, Equatable {
    enum Verdict: String, Decodable, CaseIterable {
        case yes, no, later

        func title(_ language: AppLanguage) -> String {
            switch self {
            case .yes: language.text(russian: "ДА", english: "YES", ukrainian: "ТАК")
            case .no: language.text(russian: "НЕТ", english: "NO", ukrainian: "НІ")
            case .later: language.text(russian: "ПОЗЖЕ", english: "LATER", ukrainian: "ПІЗНІШЕ")
            }
        }
    }

    let id: String
    let verdict: Verdict
    let text: String
    let gentle: Bool

    static func fallback(_ language: AppLanguage) -> [Self] {
        [
            Self(id: "backup-yes", verdict: .yes, text: language.text(
                russian: "Улыбка уже в пакете.", english: "A smile is already in the bag.", ukrainian: "Усмішка вже в пакеті."
            ), gentle: true),
            Self(id: "backup-no", verdict: .no, text: language.text(
                russian: "Касса сняла с тебя одну лишнюю заботу.",
                english: "The register took one worry off your list.",
                ukrainian: "Каса зняла з тебе один зайвий клопіт."
            ), gentle: true),
            Self(id: "backup-later", verdict: .later, text: language.text(
                russian: "Касса бережёт твоё место.", english: "The register is saving your spot.", ukrainian: "Каса береже твоє місце."
            ), gentle: true)
        ]
    }
}

public extension ReceiptGenerator {
    /// Read the last answer across intervening receipts, restarts and language changes.
    /// This print never runs the ordinary generator’s daily, bonus or anomaly accounting.
    func generateAnswer<R: OracleRandomSource>(
        profile: OracleProfile, now: Date = Date(), random: inout R
    ) -> ReceiptDocument {
        let previous = profile.history.first(where: \.isRegisterAnswer)?.registerAnswerID
        var choices = content.registerAnswers.filter {
            $0.id != previous && (!profile.settings.supportModeEnabled || $0.gentle)
        }
        if choices.isEmpty {
            choices = RegisterAnswer.fallback(language).filter { $0.id != previous }
        }
        let answer = choices[random.nextInt(upperBound: choices.count)]
        var receipt = ReceiptDocument(
            createdAt: now, kind: .regular, isDaily: false,
            shop: language.askRegisterTitle,
            cashier: language.text(russian: "Случай", english: "Chance", ukrainian: "Випадок"),
            number: String(1_000 + random.nextInt(upperBound: 9_000)),
            dateText: ReceiptDates.receiptDate(now, language: language),
            items: [], notices: [], total: "", payment: nil,
            prediction: "\(answer.verdict.title(language)). \(answer.text)",
            footer: language.answerDisclaimer, language: language
        )
        receipt.registerAnswerID = answer.id
        return profile.settings.store(at: now).issue(receipt)
    }
}
