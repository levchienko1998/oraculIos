import CryptoKit
import Foundation

enum ArchiveRole: String, Codable {
    case daily, bonus, answer, unknown
}

/// Android's source of truth is the paper, including spaces, extra lines and stamps.
/// These coordinates are independent of the six-line header on native iOS receipts.
struct AndroidOriginal: Codable, Equatable {
    let id: String
    let text: String
    let role: ArchiveRole
    let day: String?
    let itemLines: [Int]

    static func date(_ day: String, in calendar: Calendar) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard day.utf8.count == 10, parts.count == 3, (1...9999).contains(parts[0]),
              (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)
        guard let date = local.date(from: components), ReceiptDates.dayKey(date, calendar: local) == day else { return nil }
        return date
    }
}

extension ReceiptDocument {
    var issueDay: String? {
        if let androidOriginal { return androidOriginal.day }
        if let transferredDay { return transferredDay }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return ReceiptDates.dayKey(createdAt, calendar: calendar)
    }

    func issueDate(in calendar: Calendar) -> Date? {
        guard let androidOriginal else { return createdAt }
        return androidOriginal.day.flatMap { AndroidOriginal.date($0, in: calendar) }
    }
}

/// An immutable plan, computed without saving or mutating the live profile.
/// If the profile changes during review, the user must review the file again.
public struct ArchiveTransfer {
    public enum Failure: Error { case invalid, unsupported, tooLarge, stale }
    public static let byteLimit = 10 * 1024 * 1024
    private static let receiptLimit = 10_000
    private let original: OracleProfile
    private let result: OracleProfile
    public let added: Int
    public let duplicates: Int
    public let conflicts: Int
    public let collectionChanges: Bool

    public func merging(into profile: OracleProfile) throws -> OracleProfile {
        guard profile == original else { throw Failure.stale }
        return result
    }

    private struct File: Codable {
        var format = "fiscal-oracle-archive"
        var version = 1
        let receipts: [Entry]
        let anomalies: [String: AnomalyProgress]
        let badge: ReceiptKind?

        func validate() throws {
            guard format == "fiscal-oracle-archive" else { throw Failure.invalid }
            guard version == 1 else { throw Failure.unsupported }
            guard receipts.count <= receiptLimit else { throw Failure.tooLarge }
            for (key, value) in anomalies {
                guard ReceiptKind(rawValue: key)?.isRare == true, (1...1_000_000_000).contains(value.count),
                      value.lastDate.utf16.count <= 128 else { throw Failure.invalid }
            }
            if let badge, anomalies[badge.rawValue] == nil { throw Failure.invalid }
        }
    }

    public static func export(_ profile: OracleProfile) throws -> Data {
        guard profile.history.count <= receiptLimit else { throw Failure.tooLarge }
        var snapshot = profile
        snapshot.reconcileAnomalyCollection()
        let file = File(receipts: snapshot.history.map(Entry.init), anomalies: snapshot.anomalies.filter {
            ReceiptKind(rawValue: $0.key)?.isRare == true && $0.value.count > 0
        }, badge: snapshot.activeAnomalyBadge)
        try file.validate()
        for entry in file.receipts { try entry.validate() }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(file)
        guard data.count <= byteLimit else { throw Failure.tooLarge }
        return data
    }

    public init(data: Data, into profile: OracleProfile) throws {
        guard data.count <= Self.byteLimit else { throw Failure.tooLarge }
        guard String(data: data, encoding: .utf8) != nil else { throw Failure.invalid }
        let file = try JSONDecoder().decode(File.self, from: data)
        try file.validate()

        var merged = profile
        var byID = [String: Entry]()
        var byText = [Data: Entry]()
        func register(_ entry: Entry) {
            byID[entry.id.lowercased()] = entry
            byText[Data(entry.text.utf8)] = entry
        }
        for receipt in profile.history { register(Entry(receipt)) }

        var duplicates = 0, conflicts = 0
        for entry in file.receipts {
            try entry.validate()
            if let prior = byID[entry.id.lowercased()] ?? byText[Data(entry.text.utf8)] {
                if entry.matches(prior) { duplicates += 1 } else { conflicts += 1 }
                continue
            }
            // Never reattach an evicted daily receipt through an imported UUID.
            let document = entry.document()
            if document.id == profile.lastDailyReceiptID {
                conflicts += 1
                continue
            }
            merged.history.append(document)
            register(entry)
        }
        for (key, progress) in file.anomalies {
            var local = merged.anomalies[key] ?? AnomalyProgress()
            if local.lastDate.isEmpty || (progress.count > local.count && !progress.lastDate.isEmpty) {
                local.lastDate = progress.lastDate
            }
            local.count = max(local.count, progress.count)
            merged.anomalies[key] = local
        }
        merged.reconcileAnomalyCollection()
        let knownFinds = ReceiptKind.rareCases.reduce(0) { $0 + merged.anomaly(for: $1).count }
        merged.rareReceiptCount = max(merged.rareReceiptCount, knownFinds)
        if merged.activeAnomalyBadge == nil, let badge = file.badge { merged.setAnomalyBadge(badge) }
        original = profile
        result = merged
        added = merged.history.count - profile.history.count
        self.duplicates = duplicates
        self.conflicts = conflicts
        collectionChanges = merged.anomalies != profile.anomalies || merged.activeAnomalyBadge != profile.activeAnomalyBadge
    }

    private enum Language: String, Codable {
        case ru, uk, en
        init(_ value: AppLanguage) {
            switch value {
            case .russian: self = .ru
            case .english: self = .en
            case .ukrainian: self = .uk
            }
        }
        var app: AppLanguage {
            switch self {
            case .ru: .russian
            case .uk: .ukrainian
            case .en: .english
            }
        }
    }

    private struct Entry: Codable {
        let id: String
        let text: String
        let language: Language?
        let role: ArchiveRole
        let kind: ReceiptKind
        let day: String?
        let favorite: Bool
        let canceledLines: [Int]
        let outcome: ForecastOutcome?
        let ios: ReceiptDocument?

        init(_ document: ReceiptDocument) {
            id = document.androidOriginal?.id ?? document.id.uuidString
            let lines = document.textLines
            text = lines.joined(separator: "\n")
            language = document.language.map(Language.init)
            role = document.androidOriginal?.role ?? (document.isRegisterAnswer ? .answer : document.isDaily ? .daily : .bonus)
            kind = document.kind
            day = document.issueDay
            favorite = document.isFavorite
            canceledLines = lines.indices.filter { document.isCanceledLine(at: $0) }
            outcome = document.forecastOutcome
            // Keep all native layout fields and item IDs, with one authority for edits.
            if document.androidOriginal != nil {
                ios = nil
            } else {
                var native = document
                native.favorite = nil
                native.forecastOutcomeKey = nil
                native.cancellationIDs = nil
                native.transferredDay = nil
                ios = native
            }
        }

        func matches(_ other: Self) -> Bool {
            text.utf8.elementsEqual(other.text.utf8) && language == other.language && role == other.role &&
                kind == other.kind && day == other.day && favorite == other.favorite &&
                Set(canceledLines) == Set(other.canceledLines) && outcome == other.outcome
        }

        func validate() throws {
            guard text.utf8.count <= 65_536, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !text.contains("\0"), outcome == nil || (role == .daily && day != nil),
                  role != .answer || kind == .regular else { throw Failure.invalid }
            let lines = text.components(separatedBy: "\n")
            guard lines.count <= 256, Set(canceledLines).count == canceledLines.count,
                  canceledLines.allSatisfy({ lines.indices.contains($0) &&
                      lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("1 x ") })
            else { throw Failure.invalid }
            if let day, AndroidOriginal.date(day, in: .current) == nil { throw Failure.invalid }
            if let native = ios {
                guard native.androidOriginal == nil, native.transferredDay == nil, UUID(uuidString: id) == native.id,
                      native.kind == kind, language?.app == native.language, day != nil,
                      (-62_135_596_800..<253_402_300_800).contains(native.createdAt.timeIntervalSince1970),
                      native.isDaily == (role == .daily), native.isRegisterAnswer == (role == .answer),
                      role != .unknown, native.items.count <= 256, native.notices.count <= 256,
                      Set(native.items.map(\.id)).count == native.items.count,
                      native.textLines.joined(separator: "\n").utf8.elementsEqual(text.utf8),
                      canceledLines.allSatisfy({ native.items.indices.contains($0 - 6) }) else { throw Failure.invalid }
            } else {
                guard id.utf8.count == 64, id.lowercased() == SHA256.hash(data: Data(text.utf8))
                    .map({ String(format: "%02x", $0) }).joined() else { throw Failure.invalid }
            }
        }

        func document() -> ReceiptDocument {
            var receipt = ios ?? androidDocument()
            if ios != nil, receipt.issueDay != day { receipt.transferredDay = day }
            receipt.isFavorite = favorite
            receipt.forecastOutcomeKey = outcome?.rawValue
            let canceled = Set(canceledLines)
            receipt.canceledItemIDs = Set(receipt.items.indices.compactMap { index in
                let line = receipt.androidOriginal?.itemLines[index] ?? (index + 6)
                return canceled.contains(line) ? receipt.items[index].id : nil
            })
            return receipt
        }

        private func androidDocument() -> ReceiptDocument {
            let lines = text.components(separatedBy: "\n")
            let trimmed = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            let prefixes = ["ЧЕК N", "ЧЕК №", "RECEIPT No."]
            let header = trimmed.prefix(4).firstIndex { line in prefixes.contains(where: line.hasPrefix) }
            var number = "", date = "", cashier = "", shop = ""
            if let header, let prefix = prefixes.first(where: trimmed[header].hasPrefix) {
                number = String(trimmed[header].dropFirst(prefix.count)).components(separatedBy: " / ").first?
                    .trimmingCharacters(in: .whitespaces) ?? ""
                if header == 3 {
                    shop = lines[1]
                    cashier = String(lines[2].split(separator: ":", maxSplits: 1).dropFirst().first ?? "")
                        .trimmingCharacters(in: .whitespaces)
                }
                if lines.indices.contains(header + 1) {
                    let next = trimmed[header + 1]
                    if next.hasPrefix("Дата:") || next.hasPrefix("Date:") {
                        date = String(next.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                    }
                }
            }
            let itemLines = trimmed.indices.filter { trimmed[$0].hasPrefix("1 x ") }
            let items = itemLines.map { index -> ReceiptItem in
                let item = trimmed[index].dropFirst(4)
                guard let split = item.lastIndex(of: " ") else {
                    return ReceiptItem(displayName: String(item), price: "")
                }
                return ReceiptItem(displayName: String(item[..<split]).trimmingCharacters(in: .whitespaces),
                                   price: String(item[item.index(after: split)...]))
            }
            let labels = ["ПРЕДСКАЗАНИЕ:", "ПЕРЕДБАЧЕННЯ:", "FORECAST:", "ОТВЕТ:", "ВІДПОВІДЬ:", "ANSWER:"]
            var prediction = "", footer = ""
            if let index = trimmed.firstIndex(where: labels.contains) {
                let content = lines.dropFirst(index + 1)
                let quote = content.prefix { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                prediction = quote.joined(separator: "\n")
                footer = content.dropFirst(quote.count).first(where: { !$0.isEmpty }) ?? ""
            }

            // The old iOS model requires an instant. Never use the placeholder or the
            // printed (possibly fictional) date as provenance; issueDate reads only day.
            var document = ReceiptDocument(
                createdAt: day.flatMap { AndroidOriginal.date($0, in: .current) } ?? .distantPast,
                kind: kind, isDaily: role == .daily, shop: shop, cashier: cashier, number: number,
                dateText: date, items: items, notices: [], total: "", payment: nil,
                prediction: prediction, footer: footer
            )
            document.language = language?.app
            document.androidOriginal = AndroidOriginal(id: id, text: text, role: role, day: day, itemLines: itemLines)
            if lines.count > 2 {
                let stamp = lines[lines.count - 2]
                for (prefix, store) in [("+ H-01", FateStore.hope), ("[ B-02", .bureau), ("* N-03", .night),
                                        ("* Y-04 · ", .newYear)]
                    where stamp.hasPrefix(prefix) {
                    document.storeImprint = FateStoreImprint(storeKey: store.rawValue, title: lines[0],
                                                            stamp: stamp, farewell: lines[lines.count - 1])
                }
            }
            return document
        }
    }
}
