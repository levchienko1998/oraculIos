import XCTest
@testable import FiscalOracleCore

final class ReceiptSharingTests: XCTestCase {
    func testFormatsAndLocalizedTitles() {
        let formats = ReceiptShareFormat.allCases
        XCTAssertEqual(formats, [.receipt, .square, .story])
        XCTAssertEqual(ReceiptShareFormat.pixelWidth, 1080)
        XCTAssertEqual(formats.map(\.pixelHeight), [nil, 1080, 1920])
        XCTAssertEqual(formats.map { $0.title(language: .english) }, ["Receipt", "Square", "Story"])
        XCTAssertEqual(formats.map { $0.title(language: .ukrainian) }, ["Чек", "Квадрат", "Сторіс"])
        XCTAssertEqual(formats.map { $0.title(language: .russian) }, ["Чек", "Квадрат", "Сторис"])
    }

    func testForecastOnlySharesPredictionAndIgnoresCanceledItems() throws {
        var receipt = makeReceipt()
        receipt.canceledItemIDs = [receipt.items[0].id]
        let card = try XCTUnwrap(receipt.cardContent(for: .forecast))

        XCTAssertEqual(card.brand, "FISCAL ORACLE")
        XCTAssertEqual(card.label, "FORECAST")
        XCTAssertEqual(card.receiptNumber, "RECEIPT No. 0042")
        XCTAssertEqual(card.typeLabel, "DAILY")
        XCTAssertEqual(card.text, receipt.prediction)
        XCTAssertEqual(card.shareText, receipt.prediction)
        XCTAssertFalse(card.isCanceled)
    }

    func testItemSharesOnlyTheFullDisplayName() throws {
        let receipt = makeReceipt()
        let item = receipt.items[0]
        let card = try XCTUnwrap(receipt.cardContent(for: .item(item.id)))

        XCTAssertGreaterThan(item.displayName.count, 25)
        XCTAssertNotEqual(item.displayName, item.canonicalName)
        XCTAssertEqual(card.label, "ITEM")
        XCTAssertEqual(card.text, item.displayName)
        XCTAssertEqual(card.shareText, item.displayName)
    }

    func testCancellationUsesIdentityEvenWhenNamesMatchAndRowsMove() throws {
        var receipt = makeReceipt()
        let first = receipt.items[0]
        let second = ReceiptItem(displayName: first.displayName, price: "0.00")
        receipt.items = [second, first]
        receipt.canceledItemIDs = [first.id]
        let original = receipt
        let active = try XCTUnwrap(receipt.cardContent(for: .item(second.id)))
        let canceled = try XCTUnwrap(receipt.cardContent(for: .item(first.id)))

        XCTAssertFalse(active.isCanceled)
        XCTAssertEqual(active.shareText, second.displayName)
        XCTAssertTrue(canceled.isCanceled)
        XCTAssertEqual(canceled.label, "CANCELED")
        XCTAssertEqual(canceled.text, first.displayName)
        XCTAssertEqual(canceled.shareText, "[CANCELED] \(first.displayName)")
        XCTAssertEqual(receipt, original)
    }

    func testUkrainianReceiptKeepsItsLanguageAndRareType() throws {
        var receipt = makeReceipt()
        receipt.language = .ukrainian
        receipt.kind = .future
        let id = receipt.items[0].id
        let card = try XCTUnwrap(receipt.cardContent(for: .item(id)))

        XCTAssertEqual(card.brand, "ФІСКАЛЬНИЙ ОРАКУЛ")
        XCTAssertEqual(card.label, "ПОЗИЦІЯ")
        XCTAssertEqual(card.receiptNumber, "ЧЕК № 0042")
        XCTAssertEqual(card.typeLabel, "МАЙБУТНЄ")
        XCTAssertEqual(receipt.cardContent(for: .forecast)?.label, "ПЕРЕДБАЧЕННЯ")
        receipt.canceledItemIDs = [id]
        XCTAssertEqual(receipt.cardContent(for: .item(id))?.shareText, "[СКАСОВАНО] \(card.text)")
    }

    func testLegacyReceiptWithoutLanguageUsesRussian() throws {
        var receipt = makeReceipt()
        receipt.language = nil
        receipt.isDaily = false
        let id = receipt.items[0].id
        let card = try XCTUnwrap(receipt.cardContent(for: .item(id)))

        XCTAssertEqual(card.brand, "ФИСКАЛЬНЫЙ ОРАКУЛ")
        XCTAssertEqual(card.label, "ПОЗИЦИЯ")
        XCTAssertEqual(card.receiptNumber, "ЧЕК N 0042")
        XCTAssertEqual(card.typeLabel, "БОНУС")
        XCTAssertEqual(receipt.cardContent(for: .forecast)?.label, "ПРЕДСКАЗАНИЕ")
        receipt.canceledItemIDs = [id]
        XCTAssertEqual(receipt.cardContent(for: .item(id))?.shareText, "[ОТМЕНЕНО] \(card.text)")
    }

    func testStaleAndBlankSelectionsDoNotFallBackToOtherContent() {
        var receipt = makeReceipt()
        let removed = receipt.items.removeFirst()
        receipt.canceledItemIDs = [removed.id]
        XCTAssertNil(receipt.cardContent(for: .item(removed.id)))

        receipt.items[0].displayName = " \t\n"
        XCTAssertNil(receipt.cardContent(for: .item(receipt.items[0].id)))
        receipt.prediction = ""
        XCTAssertNil(receipt.cardContent(for: .forecast))
        receipt.prediction = " \n"
        XCTAssertNil(receipt.cardContent(for: .forecast))
    }

    private func makeReceipt() -> ReceiptDocument {
        ReceiptDocument(
            createdAt: Date(timeIntervalSince1970: 0),
            kind: .regular,
            isDaily: true,
            shop: "Chance",
            cashier: "Universe",
            number: "0042",
            dateText: "01.01.1970",
            items: [
                ReceiptItem(displayName: "Discount: One more quiet afternoon", price: "1.00"),
                ReceiptItem(displayName: "Spare luck", price: "2.00")
            ],
            notices: ["Private notice"],
            total: "3.00",
            payment: "Card",
            prediction: "Take a walk.",
            footer: "Thank you.",
            language: .english
        )
    }
}
