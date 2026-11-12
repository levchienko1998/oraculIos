import XCTest
@testable import FiscalOracleCore

final class ArchiveTests: XCTestCase {
    func testArchiveKeepsDailyAndFavoritesAfterManyBonusReceipts() {
        var profile = OracleProfile()
        var daily = makeReceipt(isDaily: true)
        daily.isFavorite = true
        profile.addToHistory(daily)
        profile.lastDailyKey = ReceiptDates.dayKey(daily.createdAt)
        profile.lastDailyReceiptID = daily.id

        for _ in 0..<100 {
            profile.addToHistory(makeReceipt())
        }

        XCTAssertEqual(profile.history.count, 101)
        XCTAssertEqual(profile.history.last, daily)
        XCTAssertEqual(profile.history.first(where: { $0.id == profile.lastDailyReceiptID }), daily)
        XCTAssertEqual(profile.archiveReceipts(favoritesOnly: true), [daily])
    }

    func testAddingSameReceiptAndUpdatingItPreserveOrderWithoutDuplicates() {
        var profile = OracleProfile()
        var older = makeReceipt()
        let newer = makeReceipt()
        profile.addToHistory(older)
        profile.addToHistory(newer)
        profile.addToHistory(older)

        XCTAssertEqual(profile.history.map(\.id), [newer.id, older.id])

        older.isFavorite = true
        older.canceledItemIDs.insert(older.items[0].id)
        profile.updateReceipt(older)
        XCTAssertEqual(profile.history, [newer, older])

        older.prediction = "An updated forecast."
        profile.addToHistory(older)
        XCTAssertEqual(profile.history, [newer, older])

        profile.updateReceipt(makeReceipt())
        XCTAssertEqual(profile.history, [newer, older])
    }

    func testFavoriteTogglePreservesOrderAndIgnoresUnknownReceipt() {
        var profile = OracleProfile()
        let older = makeReceipt()
        let newer = makeReceipt()
        profile.addToHistory(older)
        profile.addToHistory(newer)

        profile.toggleFavorite(receiptID: older.id)
        XCTAssertEqual(profile.history.map(\.id), [newer.id, older.id])
        XCTAssertTrue(profile.history[1].isFavorite)
        profile.toggleFavorite(receiptID: UUID())
        XCTAssertEqual(profile.history.count, 2)
        profile.toggleFavorite(receiptID: older.id)
        XCTAssertFalse(profile.history[1].isFavorite)
    }

    func testFavoritesAndCanceledItemsRoundTripThroughJSON() throws {
        var receipt = makeReceipt()
        receipt.isFavorite = true
        receipt.canceledItemIDs = Set(receipt.items.map(\.id))
        var profile = OracleProfile()
        profile.addToHistory(receipt)
        profile.lastDailyReceiptID = receipt.id

        let data = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(OracleProfile.self, from: data)

        XCTAssertEqual(decoded, profile)
        XCTAssertTrue(decoded.history[0].isFavorite)
        XCTAssertEqual(decoded.history[0].canceledItemIDs, Set(receipt.items.map(\.id)))
    }

    func testLegacyReceiptWithoutArchiveFieldsDecodesWithEmptyInteractionState() throws {
        let receipt = makeReceipt(language: .russian)
        let encoded = try JSONEncoder().encode(receipt)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "favorite")
        object.removeValue(forKey: "cancellationIDs")
        object.removeValue(forKey: "language")
        let legacyData = try JSONSerialization.data(withJSONObject: object)

        let decoded = try JSONDecoder().decode(ReceiptDocument.self, from: legacyData)

        XCTAssertEqual(decoded.id, receipt.id)
        XCTAssertFalse(decoded.isFavorite)
        XCTAssertTrue(decoded.canceledItemIDs.isEmpty)
        XCTAssertEqual(decoded.receiptLanguage, .russian)
        XCTAssertEqual(decoded.textLines, receipt.textLines)
    }

    func testCanceledLineMappingUsesItemIdentityAndLeavesReceiptTextUnchanged() {
        var receipt = makeReceipt()
        // Identical labels must not cause cancellation to strike through both rows.
        receipt.items[1].displayName = receipt.items[0].displayName
        let originalLines = receipt.textLines
        receipt.canceledItemIDs = [receipt.items[1].id, UUID()]

        XCTAssertFalse(receipt.isCanceledLine(at: -1))
        XCTAssertFalse(receipt.isCanceledLine(at: 5))
        XCTAssertFalse(receipt.isCanceledLine(at: 6))
        XCTAssertTrue(receipt.isCanceledLine(at: 7))
        XCTAssertFalse(receipt.isCanceledLine(at: 8))
        XCTAssertFalse(receipt.isCanceledLine(at: 10_000))
        XCTAssertEqual(receipt.textLines, originalLines)

        let sharedLines = receipt.plainText.components(separatedBy: "\n")
        XCTAssertEqual(sharedLines[6], originalLines[6])
        XCTAssertEqual(sharedLines[7], "[CANCELED] " + originalLines[7])
        XCTAssertEqual(sharedLines.filter { $0.hasPrefix("[CANCELED]") }.count, 1)

        receipt.language = .russian
        XCTAssertTrue(receipt.plainText.contains("[ОТМЕНЕНО]"))
        XCTAssertFalse(receipt.plainText.contains("[CANCELED]"))
    }

    func testArchiveSearchMatchesCompleteNamesDatesAndLocalizedReceiptTypes() {
        var profile = OracleProfile()
        var receipt = makeReceipt(kind: .future)
        receipt.shop = "Café of coincidences"
        receipt.number = "8741"
        receipt.prediction = "A little kindness will find you."
        receipt.notices = ["Rare notice: mind the coincidence"]
        receipt.total = "just enough courage"
        receipt.payment = "paid in optimism"
        receipt.footer = "Keep this paper for tomorrow"
        receipt.items[0].displayName = "A remarkably long line with a searchable ending"
        profile.addToHistory(receipt)

        for query in [
            "  CAFE  ", "8741", "KINDNESS", "searchable ending", receipt.dateText,
            ReceiptDates.dayKey(receipt.createdAt), "FUTURE", "БУДУЩЕГО", "Вселенная",
            "mind the coincidence", "enough courage", "paid in optimism", "paper for tomorrow"
        ] {
            XCTAssertEqual(profile.archiveReceipts(query: query), [receipt], "Query: \(query)")
        }
        XCTAssertTrue(profile.archiveReceipts(query: "not present").isEmpty)
    }

    func testArchiveSearchCombinesFavoriteAndRareFiltersAcrossLanguages() {
        var profile = OracleProfile()
        var englishRare = makeReceipt(language: .english, kind: .future)
        englishRare.isFavorite = true
        var russianRegular = makeReceipt(language: .russian)
        russianRegular.isFavorite = true
        let russianRare = makeReceipt(language: .russian, kind: .future)
        profile.addToHistory(englishRare)
        profile.addToHistory(russianRegular)
        profile.addToHistory(russianRare)

        XCTAssertEqual(profile.archiveReceipts(), [russianRare, russianRegular, englishRare])
        XCTAssertEqual(profile.archiveReceipts(query: "\n  "), profile.history)
        XCTAssertEqual(profile.archiveReceipts(favoritesOnly: true), [russianRegular, englishRare])
        XCTAssertEqual(profile.archiveReceipts(rareOnly: true), [russianRare, englishRare])
        XCTAssertEqual(
            profile.archiveReceipts(query: "будущего", favoritesOnly: true, rareOnly: true),
            [englishRare]
        )
        XCTAssertTrue(profile.archiveReceipts(query: "обычный", rareOnly: true).isEmpty)
    }

    func testRepositoryRetainsArchiveStateAfterReload() throws {
        let suite = "ArchiveTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = ProfileRepository(defaults: defaults)
        var profile = OracleProfile()
        var receipt = makeReceipt(isDaily: true)
        receipt.isFavorite = true
        receipt.canceledItemIDs.insert(receipt.items[0].id)
        profile.addToHistory(receipt)
        profile.lastDailyReceiptID = receipt.id
        profile.lastDailyKey = ReceiptDates.dayKey(receipt.createdAt)
        for _ in 0..<50 { profile.addToHistory(makeReceipt()) }

        repository.save(profile)

        XCTAssertEqual(repository.load(), profile)
    }

    private func makeReceipt(
        language: AppLanguage = .english,
        kind: ReceiptKind = .regular,
        isDaily: Bool = false
    ) -> ReceiptDocument {
        let date = Date(timeIntervalSince1970: 1_791_536_400)
        return ReceiptDocument(
            createdAt: date,
            kind: kind,
            isDaily: isDaily,
            shop: "Киоск случайностей",
            cashier: "Вселенная",
            number: "1234",
            dateText: ReceiptDates.receiptDate(date, language: language),
            items: [
                ReceiptItem(displayName: "Small victory", price: "0.00"),
                ReceiptItem(displayName: "Запас доброты", price: "0.00")
            ],
            notices: [],
            total: "almost normal",
            payment: nil,
            prediction: "One step at a time.",
            footer: "Thank you.",
            language: language
        )
    }
}
