import XCTest
@testable import FiscalOracleCore

final class RegisterAnswerTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private struct Pick: OracleRandomSource {
        let index: Int
        mutating func nextInt(upperBound: Int) -> Int { min(index, upperBound - 1) }
    }

    func testEveryLocaleHasTheSameBalancedAnswerIDsAndSupportSubset() throws {
        var gentleIDs: Set<String>?
        for language in AppLanguage.allCases {
            let rows = try ReceiptContent.load(language: language).registerAnswers
            XCTAssertEqual(rows.count, 24)
            XCTAssertEqual(Set(rows.map(\.text)).count, 24)
            for verdict in RegisterAnswer.Verdict.allCases {
                let group = rows.filter { $0.verdict == verdict }
                XCTAssertEqual(Set(group.map(\.id)), Set((1...8).map { "\(verdict.rawValue)0\($0)" }))
                XCTAssertGreaterThanOrEqual(group.filter(\.gentle).count, 4)
            }
            let ids = Set(rows.filter(\.gentle).map(\.id))
            if let gentleIDs { XCTAssertEqual(ids, gentleIDs) }
            gentleIDs = ids
        }
    }

    func testAnswerReceiptAndCardShowTheVerdictAndDisclaimerWithoutItemsOrOffers() throws {
        for language in AppLanguage.allCases {
            let content = try ReceiptContent.load(language: language)
            let generator = ReceiptGenerator(content: content, language: language)
            let profile = OracleProfile()
            for (index, row) in content.registerAnswers.enumerated() {
                var random = Pick(index: index)
                let answer = generator.generateAnswer(profile: profile, now: now, random: &random)
                XCTAssertEqual(answer.registerAnswerID, row.id)
                XCTAssertEqual(answer.typeLabel, language.answerLabel)
                XCTAssertEqual(answer.prediction, "\(row.verdict.title(language)). \(row.text)")
                XCTAssertEqual(answer.footer, language.answerDisclaimer)
                XCTAssertTrue(answer.plainText.contains("\(language.answerLabel):\n\(answer.prediction)"))
                XCTAssertTrue(answer.plainText.hasSuffix(answer.footer))
                XCTAssertTrue(answer.items.isEmpty)
                XCTAssertFalse(answer.textLines.indices.contains(where: answer.isCanceledLine(at:)))
                XCTAssertNil(answer.cardContent(for: .item(UUID())))
                XCTAssertTrue(generator.makeOffers(for: answer, profile: profile, random: &random).isEmpty)
                let card = try XCTUnwrap(answer.cardContent(for: .forecast))
                XCTAssertEqual(card.label, language.answerLabel)
                XCTAssertEqual(card.text, answer.prediction)
                XCTAssertEqual(card.disclaimer, answer.footer)
                XCTAssertEqual(card.shareText, "\(answer.prediction)\n\(answer.footer)")
            }
        }
    }

    func testAnswersBeforeAndAfterRareDailyDoNotConsumePrintsOrChangeWidgetOrAnomalies() throws {
        let generator = ReceiptGenerator(content: try ReceiptContent.load())
        var profile = OracleProfile()
        var random = Pick(index: 0)
        let first = generator.generateAnswer(profile: profile, now: now, random: &random)
        profile.addToHistory(first)
        XCTAssertFalse(first.isDaily)
        XCTAssertFalse(first.kind.isRare)
        XCTAssertNil(profile.lastDailyKey)
        XCTAssertNil(profile.widgetSnapshot(at: now).prediction)
        XCTAssertEqual(profile.dailyReceiptCount, 0)

        let daily = generator.generate(daily: true, profile: &profile, now: now, random: &random)
        profile.addToHistory(daily)
        profile.lastDailyKey = ReceiptDates.dayKey(now)
        profile.lastDailyReceiptID = daily.id
        XCTAssertTrue(daily.kind.isRare)
        let snapshot = profile.widgetSnapshot(at: now)
        XCTAssertEqual(snapshot.prediction, daily.prediction)
        var expected = profile
        let second = generator.generateAnswer(profile: profile, now: now, random: &random)
        profile.addToHistory(second)
        profile.reconcileAnomalyCollection()
        expected.history.insert(second, at: 0)
        XCTAssertEqual(profile, expected)
        XCTAssertEqual(profile.widgetSnapshot(at: now), snapshot)
        XCTAssertEqual(profile.archiveReceipts(rareOnly: true), [daily])
        generator.recordShare(of: second, profile: &profile)
        expected.shareCount += 1
        XCTAssertEqual(profile, expected)
    }

    func testFavoriteAndRepeatGuardSurviveBonusRestartAndLanguageChange() throws {
        let uk = ReceiptGenerator(content: try ReceiptContent.load(language: .ukrainian), language: .ukrainian)
        let en = ReceiptGenerator(content: try ReceiptContent.load(language: .english), language: .english)
        var random = Pick(index: 0)
        var profile = OracleProfile()
        profile.settings.selectedLanguage = .ukrainian
        var first = uk.generateAnswer(profile: profile, now: now, random: &random)
        profile.addToHistory(first)
        profile.toggleFavorite(receiptID: first.id)
        first.isFavorite = true
        var last = Pick(index: 999)
        let bonus = uk.generate(daily: false, profile: &profile, now: now, random: &last)
        profile.addToHistory(bonus)
        XCTAssertFalse(bonus.isRegisterAnswer)
        XCTAssertFalse(bonus.isDaily)
        XCTAssertFalse(bonus.items.isEmpty)
        XCTAssertEqual(profile.extraReceiptCount, 1)

        profile.settings.selectedLanguage = .english
        let restored = try JSONDecoder().decode(OracleProfile.self, from: JSONEncoder().encode(profile))
        let saved = restored.archiveReceipts(query: "Answer", favoritesOnly: true)
        XCTAssertEqual(saved, [first])
        XCTAssertEqual(saved.first?.receiptLanguage, .ukrainian)
        XCTAssertEqual(saved.first?.plainText, first.plainText)
        let next = en.generateAnswer(profile: restored, now: now, random: &random)
        XCTAssertEqual(next.receiptLanguage, .english)
        XCTAssertNotEqual(next.registerAnswerID, first.registerAnswerID)
    }

    func testSupportUsesOnlyGentleAnswersEvenWithMissingContent() throws {
        for language in AppLanguage.allCases {
            for content in [try ReceiptContent.load(language: language), ReceiptContent.fallback(for: language)] {
                let generator = ReceiptGenerator(content: content, language: language)
                let pool = content.registerAnswers.isEmpty ? RegisterAnswer.fallback(language) : content.registerAnswers
                let allowed = Set(pool.filter(\.gentle).map(\.id))
                var profile = OracleProfile()
                profile.settings.supportModeEnabled = true
                for index in 0..<32 {
                    var random = Pick(index: index)
                    let answer = generator.generateAnswer(profile: profile, now: now, random: &random)
                    XCTAssertTrue(allowed.contains(try XCTUnwrap(answer.registerAnswerID)))
                    XCTAssertNotEqual(answer.registerAnswerID, profile.history.first?.registerAnswerID)
                    profile.addToHistory(answer)
                }
            }
        }
    }

    func testLegacyReceiptWithoutAnswerIDStaysOrdinary() throws {
        let generator = ReceiptGenerator(content: .fallback)
        var profile = OracleProfile()
        var random = Pick(index: 999)
        let bonus = generator.generate(daily: false, profile: &profile, now: now, random: &random)
        profile.addToHistory(bonus)
        let legacy = try JSONEncoder().encode(profile)
        XCTAssertFalse(String(decoding: legacy, as: UTF8.self).contains("registerAnswerID"))
        let restored = try JSONDecoder().decode(OracleProfile.self, from: legacy)
        XCTAssertEqual(restored, profile)
        XCTAssertFalse(bonus.isRegisterAnswer)
        XCTAssertTrue(generator.generateAnswer(profile: restored, now: now, random: &random).isRegisterAnswer)
    }
}
