import SwiftUI
import UIKit
import AVFoundation
import WidgetKit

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
    @Published private(set) var isTearing = false
    @Published private(set) var systemReduceMotion = false
    @Published var offers: [ReceiptOffer] = []
    @Published var acceptedOfferIDs: Set<UUID> = []
    @Published private(set) var currentDayKey = ReceiptDates.dayKey(Date())
    @Published var message: AppMessage?
    @Published var reminderStatus: ReminderStatus = .ready
    var reminderTask: Task<Void, Never>?

    var hasPrintedToday: Bool { profile.lastDailyKey == currentDayKey }
    var showingDailyReceipt: Bool {
        hasPrintedToday && currentReceipt?.isDaily == true && currentReceipt?.id == profile.lastDailyReceiptID
    }
    var isBusy: Bool { isPrinting || isTearing }
    var animatesPaper: Bool { profile.settings.shouldAnimatePrinting(systemReduceMotion: systemReduceMotion) }

    private let repository: ProfileRepository
    private var generator: ReceiptGenerator
    private var random = SystemOracleRandom()
    private var printingTask: Task<Void, Never>?
    private var tearingTask: Task<Void, Never>?
    private var isApplicationActive = true
    private let printerAudio = PrinterAudioFeedback()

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

        if let saved = profile.lastPrintedReceipt(for: currentDayKey) {
            openArchivedReceipt(saved)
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
        reminderTask?.cancel()
        printingTask?.cancel()
        tearingTask?.cancel()
    }

    func printDailyReceipt() {
        guard !isBusy else { return }
        reloadGeneratorIfNeeded()
        let now = Date()
        let today = ReceiptDates.dayKey(now)
        currentDayKey = today
        guard profile.lastDailyKey != today else {
            if let saved = profile.dailyReceipt(for: today) {
                openArchivedReceipt(saved)
                return
            }
            let language = profile.settings.selectedLanguage
            message = AppMessage(
                title: language.text(russian: "ЧЕК УЖЕ ПРОБИТ", english: "RECEIPT ALREADY PRINTED", ukrainian: "ЧЕК УЖЕ ПРОБИТО"),
                body: language.text(
                    russian: "Касса выдает один чек дня. Дополнительный чек доступен на зеленой клавише.",
                    english: "The register prints one daily receipt. Use the green key for an extra receipt.", ukrainian: "Каса видає один чек дня. Додатковий чек доступний на зеленій клавіші."
                )
            )
            return
        }

        let receipt = generator.generate(daily: true, profile: &profile, now: now, random: &random)
        startPrinting(receipt)
    }

    func printExtraReceipt() {
        guard !isBusy else { return }
        reloadGeneratorIfNeeded()
        let receipt = generator.generate(daily: false, profile: &profile, random: &random)
        startPrinting(receipt)
    }

    func printWishReceipt() {
        guard !isBusy, profile.settings.fateStore == .newYear else { return }
        reloadGeneratorIfNeeded()
        let receipt = generator.generateWishReceipt(profile: &profile, random: &random)
        startPrinting(receipt)
    }

    var storeSelection: FateStore? {
        profile.settings.usesSeasonalStore ? nil : profile.settings.fateStore
    }

    func selectStore(_ store: FateStore?) {
        if let store {
            profile.settings.fateStore = store
        } else {
            profile.settings.useSeasonalStore()
        }
    }

    func printRegisterAnswer() {
        guard !isBusy else { return }
        reloadGeneratorIfNeeded()
        startPrinting(generator.generateAnswer(profile: profile, random: &random))
    }

    private func startPrinting(_ receipt: ReceiptDocument) {
        printingTask?.cancel()
        tearingTask?.cancel()
        printerAudio.stop()
        isTearing = false
        currentReceipt = receipt
        currentDayKey = ReceiptDates.dayKey(receipt.createdAt)
        profile.recordPrint(receipt)
        repository.save(profile)
        if receipt.isDaily { updateWidget() }
        offers = []
        acceptedOfferIDs = []
        isPrinting = true
        visibleLineCount = animatesPaper ? 0 : receipt.textLines.count
        haptic(.light)

        guard animatesPaper, isApplicationActive else {
            finishPrinting(receipt)
            playPrinterFeed()
            return
        }
        playPrinterFeed(looping: true)

        printingTask = Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: 150_000_000)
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

    func setPrinterSound(_ enabled: Bool) {
        guard enabled != profile.settings.printerSoundEnabled else { return }
        profile.settings.printerSoundEnabled = enabled
        if enabled { playPrinterFeed() } else { printerAudio.stop() }
    }

    private func playPrinterFeed(looping: Bool = false) {
        guard profile.settings.shouldPlayPrinterSound(isApplicationActive: isApplicationActive) else { return }
        printerAudio.play(tearing: false, looping: looping)
    }

    private func finishPrinting(_ receipt: ReceiptDocument) {
        printerAudio.stop()
        visibleLineCount = receipt.textLines.count
        isPrinting = false
        offers = profile.settings.showOffers
            ? generator.makeOffers(for: receipt, profile: profile, random: &random)
            : []
    }

    func openArchivedReceipt(_ receipt: ReceiptDocument) {
        printingTask?.cancel()
        tearingTask?.cancel()
        printerAudio.stop()
        isTearing = false
        let saved = profile.history.first(where: { $0.id == receipt.id }) ?? receipt
        currentReceipt = saved
        visibleLineCount = saved.textLines.count
        isPrinting = false
        acceptedOfferIDs = []
        offers = profile.settings.showOffers
            ? generator.makeOffers(for: saved, profile: profile, random: &random)
            : []
    }

    func cancel(_ item: ReceiptItem) -> AppMessage? {
        guard !isBusy, var receipt = currentReceipt,
              receipt.items.contains(where: { $0.id == item.id }),
              !receipt.canceledItemIDs.contains(item.id) else { return nil }
        generatorForReceipt(receipt)
            .recordCanceledItem(item, receipt: receipt, profile: &profile)
        receipt.canceledItemIDs.insert(item.id)
        profile.updateReceipt(receipt)
        currentReceipt = receipt
        repository.save(profile)
        haptic(.rigid)
        let language = profile.settings.selectedLanguage
        return AppMessage(
            title: language.text(russian: "Товар отменён", english: "Item canceled", ukrainian: "Товар скасовано"),
            body: language.text(
                russian: "«\(item.displayName)» вычеркнуто из чека. Изменение сохранено в архиве.",
                english: "“\(item.displayName)” has been crossed off the receipt and the change saved in your archive.",
                ukrainian: "«\(item.displayName)» викреслено з чека. Зміну збережено в архіві."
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

    private func generatorForReceipt(_ receipt: ReceiptDocument) -> ReceiptGenerator {
        let language = receipt.receiptLanguage
        if generator.language == language { return generator }
        let content = (try? ReceiptContent.load(language: language)) ?? .fallback(for: language)
        return ReceiptGenerator(content: content, language: language)
    }

    func recordShare(of receipt: ReceiptDocument) {
        generatorForReceipt(receipt).recordShare(of: receipt, profile: &profile)
        repository.save(profile)
        haptic(.light)
    }

    func setAnomalyBadge(_ kind: ReceiptKind?) {
        guard profile.setAnomalyBadge(kind) else { return }
        repository.save(profile)
        haptic(.light)
    }

    func mergeArchive(_ preview: ArchiveTransfer) throws {
        let merged = try preview.merging(into: profile)
        try repository.saveChecked(merged)
        profile = merged
        haptic(.light)
    }

    func setForecastOutcome(_ outcome: ForecastOutcome?, for receiptID: UUID) {
        guard profile.setForecastOutcome(outcome, for: receiptID) else { return }
        if currentReceipt?.id == receiptID {
            currentReceipt = profile.history.first { $0.id == receiptID }
        }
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
        updateWidget(now: now)
    }

    private func updateWidget(now: Date = Date()) {
        if profile.widgetSnapshot(at: now).saveIfChanged() {
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
        }
    }

    func openDailyIfAvailable() {
        refreshDay()
        settlePrinting()
        tearingTask?.cancel()
        if let daily = profile.dailyReceipt(for: currentDayKey) {
            openArchivedReceipt(daily)
        } else {
            clearPrintedPaper()
        }
    }

    func saveSettings() {
        reloadGeneratorIfNeeded()
        repository.save(profile)
        updateWidget()
        if !profile.settings.printerSoundEnabled { printerAudio.stop() }
        if isPrinting && !animatesPaper { settlePrinting() }
        // Previewing or changing the store must leave the current roll and its offers intact.
        if !profile.settings.showOffers || profile.settings.supportModeEnabled {
            offers = []
        } else if offers.isEmpty, !isPrinting, let receipt = currentReceipt {
            offers = generator.makeOffers(for: receipt, profile: profile, random: &random)
        }
    }

    func changeLanguage(_ language: AppLanguage?) {
        guard profile.settings.language != language else { return }
        profile.settings.language = language
        reloadGeneratorIfNeeded()
        repository.save(profile)
        updateWidget()
        reconcileReminder()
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
            title: language.text(russian: "ПРОФИЛЬ СБРОШЕН", english: "PROFILE RESET", ukrainian: "ПРОФІЛЬ СКИНУТО"),
            body: language.text(
                russian: "Предпочтения кассы удалены. Архив чеков сохранен.",
                english: "Register preferences were removed. Your receipt archive is unchanged.", ukrainian: "Вподобання каси видалено. Архів чеків залишився без змін."
            )
        )
    }

    func clearArchive() {
        printingTask?.cancel()
        tearingTask?.cancel()
        printerAudio.stop()
        isTearing = false
        profile.history = []
        profile.detachPaper()
        profile.lastDailyKey = nil
        profile.lastDailyReceiptID = nil
        profile.recentRareKinds = []
        profile.recentRarePredictions = [:]
        profile.clearAnomalyCollection()
        updateWidget()
        currentReceipt = nil
        visibleLineCount = 0
        offers = []
        acceptedOfferIDs = []
        isPrinting = false
        repository.save(profile)
        let language = profile.settings.selectedLanguage
        message = AppMessage(
            title: language.text(russian: "КАССА ОЧИЩЕНА", english: "REGISTER CLEARED", ukrainian: "КАСУ ОЧИЩЕНО"),
            body: language.text(
                russian: "Архив чеков и коллекция аномалий очищены. Значок снят.",
                english: "The receipt archive and anomaly collection were cleared. The badge was removed.",
                ukrainian: "Архів чеків і колекцію аномалій очищено. Значок знято."
            )
        )
    }

    private func reloadGeneratorIfNeeded() {
        let language = profile.settings.selectedLanguage
        guard generator.language != language else { return }
        let content = (try? ReceiptContent.load(language: language)) ?? .fallback(for: language)
        generator = ReceiptGenerator(content: content, language: language)
    }

    func refreshSystemLanguage() {
        guard profile.settings.language == nil else { return }
        let previousLanguage = generator.language
        reloadGeneratorIfNeeded()
        guard previousLanguage != generator.language else { return }
        reconcileReminder()
        objectWillChange.send()
        if let receipt = currentReceipt {
            offers = profile.settings.showOffers
                ? generator.makeOffers(for: receipt, profile: profile, random: &random)
                : []
        }
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard isApplicationActive, profile.settings.vibrationEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    func updateSystemReduceMotion(_ enabled: Bool) {
        systemReduceMotion = enabled
        if isPrinting && !animatesPaper { settlePrinting() }
        if isTearing && !animatesPaper {
            tearingTask?.cancel()
            clearPrintedPaper()
        }
    }

    func setApplicationActive(_ active: Bool) {
        isApplicationActive = active
        if active {
            refreshSystemLanguage()
            reconcileReminder()
        } else {
            settlePrinting()
            tearingTask?.cancel()
            if isTearing { clearPrintedPaper() }
            printerAudio.stop()
        }
    }

    func settlePrinting() {
        printingTask?.cancel()
        printerAudio.stop()
        if isPrinting, let receipt = currentReceipt { finishPrinting(receipt) }
    }

    func tearCurrentReceipt() {
        guard !isBusy, let receipt = currentReceipt else { return }
        // Detaching the paper never changes the saved document or daily allowance.
        profile.detachPaper()
        repository.save(profile)
        haptic(.rigid)
        if profile.settings.shouldPlayPrinterSound(isApplicationActive: isApplicationActive) {
            printerAudio.play(tearing: true)
        }
        guard animatesPaper else {
            clearPrintedPaper()
            return
        }
        isTearing = true
        tearingTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 240_000_000)
            guard !Task.isCancelled, let self, currentReceipt?.id == receipt.id else { return }
            clearPrintedPaper()
        }
    }

    private func clearPrintedPaper() {
        currentReceipt = nil
        visibleLineCount = 0
        offers = []
        acceptedOfferIDs = []
        isTearing = false
    }
}

/// Short, quiet, synthesized mechanical sounds; no audio files, microphone, or network.
/// Ambient playback respects the iPhone silent switch and mixes with existing audio.
private final class PrinterAudioFeedback: NSObject, AVAudioPlayerDelegate {
    private var player: AVAudioPlayer?
    private var ownsSession = false

    deinit { stop() }

    func play(tearing: Bool, looping: Bool = false) {
        stop()
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            ownsSession = true
            let audio = try AVAudioPlayer(data: Self.wave(tearing: tearing))
            audio.numberOfLoops = looping ? -1 : 0
            audio.delegate = self
            audio.volume = looping || tearing ? 0.3 : 0.5
            player = audio
            audio.prepareToPlay()
            if !audio.play() { stop() }
        } catch { stop() }
    }

    func stop() {
        guard player != nil || ownsSession else { return }
        player?.stop()
        player = nil
        ownsSession = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if self.player === player { stop() }
    }
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        if self.player === player { stop() }
    }

    private static func wave(tearing: Bool) -> Data {
        let rate = 22_050
        let count = tearing ? 3_308 : 4_410
        var data = Data()
        func ascii(_ text: String) { data.append(contentsOf: text.utf8) }
        func word<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        ascii("RIFF"); word(UInt32(36 + count * 2)); ascii("WAVEfmt ")
        word(UInt32(16)); word(UInt16(1)); word(UInt16(1)); word(UInt32(rate))
        word(UInt32(rate * 2)); word(UInt16(2)); word(UInt16(16))
        ascii("data"); word(UInt32(count * 2))
        var seed: UInt32 = 42
        for index in 0..<count {
            seed = 1_664_525 &* seed &+ 1_013_904_223
            let noise = Double(seed & 0xffff) / 32_768 - 1
            let position = Double(index) / Double(count)
            let envelope = tearing ? sin(.pi * position) : pow(max(0, sin(10 * .pi * position)), 8)
            let sample = noise * envelope * (tearing ? 0.5 : 0.32)
            word(Int16(sample * Double(Int16.max)))
        }
        return data
    }
}
