import SwiftUI
import UIKit

struct AppMessage: Identifiable {
    let id = UUID()
    let title: String
    let body: String
}

@MainActor
final class OracleViewModel: ObservableObject {
    @Published var profile: OracleProfile
    @Published var currentReceipt: ReceiptDocument?
    @Published var visibleLineCount = 0
    @Published var isPrinting = false
    @Published var offers: [ReceiptOffer] = []
    @Published var acceptedOfferIDs: Set<UUID> = []
    @Published private(set) var currentDayKey = ReceiptDates.dayKey(Date())
    @Published var message: AppMessage?

    var canceledItemIDs: Set<UUID> { currentReceipt?.canceledItemIDs ?? [] }
    var hasPrintedToday: Bool { profile.lastDailyKey == currentDayKey }

    private let repository: ProfileRepository
    private var generator: ReceiptGenerator
    private var random = SystemOracleRandom()
    private var printingTask: Task<Void, Never>?

    init(repository: ProfileRepository = ProfileRepository()) {
        self.repository = repository
        var loadedProfile = repository.load()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo-language-en") {
            loadedProfile.settings.selectedLanguage = .english
        }
        #endif
        profile = loadedProfile
        let language = loadedProfile.settings.selectedLanguage
        let content = (try? ReceiptContent.load(language: language)) ?? .fallback(for: language)
        generator = ReceiptGenerator(content: content, language: language)

        let today = ReceiptDates.dayKey(Date())
        if profile.lastDailyKey == today,
           let id = profile.lastDailyReceiptID,
           let saved = profile.history.first(where: { $0.id == id }) {
            currentReceipt = saved
            visibleLineCount = saved.textLines.count
            offers = profile.settings.showOffers
                ? generator.makeOffers(for: saved, profile: profile, random: &random)
                : []
        } else if profile.lastDailyKey == today, let latest = profile.history.first {
            // Older versions may have evicted today's receipt. Keep the terminal usable.
            openArchivedReceipt(latest)
        }

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo-receipt") {
            var demoRandom = SeededOracleRandom(seed: 42)
            let demo = generator.generate(daily: false, profile: &profile, random: &demoRandom)
            currentReceipt = demo
            visibleLineCount = demo.textLines.count
            offers = generator.makeOffers(for: demo, profile: profile, random: &demoRandom)
        }
        #endif
    }

    deinit {
        printingTask?.cancel()
    }

    func printDailyReceipt() {
        guard !isPrinting else { return }
        let now = Date()
        let today = ReceiptDates.dayKey(now)
        currentDayKey = today
        guard profile.lastDailyKey != today else {
            if let id = profile.lastDailyReceiptID,
               let saved = profile.history.first(where: { $0.id == id }) {
                openArchivedReceipt(saved)
                return
            }
            let language = profile.settings.selectedLanguage
            message = AppMessage(
                title: language.text(russian: "ЧЕК УЖЕ ПРОБИТ", english: "RECEIPT ALREADY PRINTED"),
                body: language.text(
                    russian: "Касса выдает один чек дня. Дополнительный чек доступен на зеленой клавише.",
                    english: "The register prints one daily receipt. Use the green key for an extra receipt."
                )
            )
            return
        }

        let receipt = generator.generate(daily: true, profile: &profile, now: now, random: &random)
        profile.lastDailyKey = today
        profile.lastDailyReceiptID = receipt.id
        startPrinting(receipt)
    }

    func printExtraReceipt() {
        guard !isPrinting else { return }
        let receipt = generator.generate(daily: false, profile: &profile, random: &random)
        startPrinting(receipt)
    }

    private func startPrinting(_ receipt: ReceiptDocument) {
        printingTask?.cancel()
        currentReceipt = receipt
        profile.addToHistory(receipt)
        repository.save(profile)
        offers = []
        acceptedOfferIDs = []
        isPrinting = true
        visibleLineCount = profile.settings.printSpeed == .instant ? receipt.textLines.count : 0
        haptic(.medium)

        guard profile.settings.printSpeed != .instant else {
            finishPrinting(receipt)
            return
        }

        printingTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if !profile.settings.reduceMotion {
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
            for index in receipt.textLines.indices {
                guard !Task.isCancelled else { return }
                visibleLineCount = index + 1
                let slow = profile.settings.printSpeed == .slow
                let milliseconds = slow ? (index < 8 ? 90 : 55) : (index < 8 ? 55 : 34)
                try? await Task.sleep(nanoseconds: UInt64(milliseconds) * 1_000_000)
            }
            guard !Task.isCancelled else { return }
            finishPrinting(receipt)
        }
    }

    private func finishPrinting(_ receipt: ReceiptDocument) {
        visibleLineCount = receipt.textLines.count
        isPrinting = false
        offers = profile.settings.showOffers
            ? generator.makeOffers(for: receipt, profile: profile, random: &random)
            : []
    }

    func openArchivedReceipt(_ receipt: ReceiptDocument) {
        printingTask?.cancel()
        let saved = profile.history.first(where: { $0.id == receipt.id }) ?? receipt
        currentReceipt = saved
        visibleLineCount = saved.textLines.count
        isPrinting = false
        acceptedOfferIDs = []
        offers = profile.settings.showOffers
            ? generator.makeOffers(for: saved, profile: profile, random: &random)
            : []
    }

    func cancel(_ item: ReceiptItem) {
        guard !isPrinting, var receipt = currentReceipt,
              receipt.items.contains(where: { $0.id == item.id }),
              !receipt.canceledItemIDs.contains(item.id) else { return }
        let content = (try? ReceiptContent.load(language: receipt.receiptLanguage))
            ?? .fallback(for: receipt.receiptLanguage)
        ReceiptGenerator(content: content, language: receipt.receiptLanguage)
            .recordCanceledItem(item, receipt: receipt, profile: &profile)
        receipt.canceledItemIDs.insert(item.id)
        profile.updateReceipt(receipt)
        currentReceipt = receipt
        repository.save(profile)
        haptic(.rigid)
        let language = profile.settings.selectedLanguage
        message = AppMessage(
            title: language.text(russian: "ОХРАНА, ОТМЕНА!", english: "SECURITY, CANCEL IT!"),
            body: language.text(
                russian: "Позиция «\(item.displayName)» отмечена для кассы как нежелательная.",
                english: "“\(item.displayName)” has been marked as an unwanted item."
            )
        )
    }

    func accept(_ offer: ReceiptOffer) {
        guard !acceptedOfferIDs.contains(offer.id) else { return }
        generator.recordAcceptedOffer(offer, profile: &profile)
        acceptedOfferIDs.insert(offer.id)
        repository.save(profile)
        haptic(.light)
    }

    func recordShare(of receipt: ReceiptDocument) {
        generator.recordShare(of: receipt, profile: &profile)
        repository.save(profile)
        haptic(.light)
    }

    func toggleFavorite(_ receipt: ReceiptDocument) {
        guard var saved = profile.history.first(where: { $0.id == receipt.id }) else { return }
        saved.isFavorite.toggle()
        profile.updateReceipt(saved)
        if currentReceipt?.id == saved.id { currentReceipt = saved }
        repository.save(profile)
        haptic(.light)
    }

    func refreshDay(now: Date = Date()) {
        currentDayKey = ReceiptDates.dayKey(now)
    }

    func saveSettings() {
        reloadGeneratorIfNeeded()
        repository.save(profile)
        if let receipt = currentReceipt {
            offers = profile.settings.showOffers
                ? generator.makeOffers(for: receipt, profile: profile, random: &random)
                : []
        }
    }

    func changeLanguage(_ language: AppLanguage) {
        guard profile.settings.selectedLanguage != language else { return }
        profile.settings.selectedLanguage = language
        reloadGeneratorIfNeeded()
        repository.save(profile)
        if let receipt = currentReceipt {
            offers = profile.settings.showOffers
                ? generator.makeOffers(for: receipt, profile: profile, random: &random)
                : []
        }
    }

    func resetPersonalization() {
        profile.recentItems = []
        profile.returnedItems = []
        profile.likedItems = []
        profile.recentThemes = []
        profile.recentPredictions = []
        profile.recentRareKinds = []
        profile.recentRarePredictions = [:]
        profile.shareCount = 0
        profile.rareShareCount = 0
        profile.generatedToneCounts = [:]
        profile.sharedToneCounts = [:]
        profile.themeScores = [:]
        repository.save(profile)
        let language = profile.settings.selectedLanguage
        message = AppMessage(
            title: language.text(russian: "ПРОФИЛЬ СБРОШЕН", english: "PROFILE RESET"),
            body: language.text(
                russian: "Предпочтения кассы удалены. Архив чеков сохранен.",
                english: "Register preferences were removed. Your receipt archive is unchanged."
            )
        )
    }

    func clearArchive() {
        printingTask?.cancel()
        profile.history = []
        profile.lastDailyKey = nil
        profile.lastDailyReceiptID = nil
        profile.rareReceiptCount = 0
        profile.recentRareKinds = []
        profile.recentRarePredictions = [:]
        profile.anomalies = [:]
        currentReceipt = nil
        visibleLineCount = 0
        offers = []
        acceptedOfferIDs = []
        isPrinting = false
        repository.save(profile)
        let language = profile.settings.selectedLanguage
        message = AppMessage(
            title: language.text(russian: "КАССА ОЧИЩЕНА", english: "REGISTER CLEARED"),
            body: language.text(
                russian: "Архив чеков и реестр аномалий удалены.",
                english: "The receipt archive and anomaly registry were cleared."
            )
        )
    }

    private func reloadGeneratorIfNeeded() {
        let language = profile.settings.selectedLanguage
        guard generator.language != language else { return }
        let content = (try? ReceiptContent.load(language: language)) ?? .fallback(for: language)
        generator = ReceiptGenerator(content: content, language: language)
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard profile.settings.vibrationEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
