import SwiftUI

private enum PresentedSheet: String, Identifiable {
    case archive
    case settings
    case newYear
    case cancel

    var id: String { rawValue }
}

struct MainView: View {
    @EnvironmentObject private var reminderDelegate: ReminderDelegate
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @StateObject private var viewModel = OracleViewModel()
    @State private var presentedSheet: PresentedSheet?
    @State private var receiptToShare: ReceiptDocument?
    @State private var askingRegister = false
    @GestureState private var tearDrag: CGFloat = 0

    private var language: AppLanguage { viewModel.profile.settings.selectedLanguage }
    private var festive: Bool { viewModel.profile.settings.fateStore == .newYear }

    var body: some View {
        ZStack {
            if festive {
                LinearGradient(colors: [OracleTheme.winterInk, Color(red: 0.02, green: 0.11, blue: 0.10)],
                               startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            } else {
                OracleTheme.background.ignoresSafeArea()
            }
            VStack(spacing: 10) {
                topControls
                HStack(spacing: 8) {
                    Text(festive ? FateStore.newYear.title(language: language).uppercased() :
                            language.text(russian: "ФИСКАЛЬНЫЙ ОРАКУЛ", english: "FISCAL ORACLE", ukrainian: "ФІСКАЛЬНИЙ ОРАКУЛ"))
                        .font(.system(size: 21, weight: .black, design: .rounded))
                        .foregroundStyle(festive ? OracleTheme.winterGold : .white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if let badge = viewModel.profile.activeAnomalyBadge {
                        AnomalyBadge(kind: badge)
                            .accessibilityLabel(badge.title(language: language))
                    }
                }

                if viewModel.isPrinting {
                    Text(language.text(
                        russian: "ПЕЧАТЬ · НЕ ВЫКЛЮЧАТЬ ТЕРМИНАЛ",
                        english: "PRINTING · DO NOT TURN OFF TERMINAL", ukrainian: "ДРУК · НЕ ВИМИКАТИ ТЕРМІНАЛ"
                    ))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(OracleTheme.muted)
                        .transition(.opacity)
                }

                printerHeader

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 4) {
                            if let receipt = viewModel.currentReceipt {
                                ReceiptPaperView(
                                    receipt: receipt,
                                    visibleLineCount: viewModel.visibleLineCount,
                                    offers: viewModel.offers,
                                    acceptedOfferIDs: viewModel.acceptedOfferIDs,
                                    interfaceLanguage: language,
                                    onAcceptOffer: viewModel.accept
                                )
                                .offset(
                                    x: viewModel.isTearing ? 500 : tearDrag,
                                    y: viewModel.isTearing ? 80 : (viewModel.isPrinting && viewModel.visibleLineCount == 0 ? -50 : 0)
                                )
                                .rotationEffect(.degrees(viewModel.isTearing && viewModel.animatesPaper ? 10 : 0))
                                .opacity(viewModel.isTearing || (viewModel.isPrinting && viewModel.visibleLineCount == 0) ? 0 : 1)
                                .animation(viewModel.animatesPaper ? .easeIn(duration: 0.24) : nil, value: viewModel.isTearing)
                                .animation(viewModel.animatesPaper ? .linear(duration: 0.08) : nil, value: viewModel.visibleLineCount)
                            } else {
                                BlankReceiptView(language: language, hasPrintedToday: viewModel.hasPrintedToday, festive: festive)
                            }
                        }
                        .id("receipt-bottom")
                        .padding(.horizontal, 4)
                    }
                    .background {
                        RoundedRectangle(cornerRadius: 7)
                            .fill(festive ? .black.opacity(0.18) : OracleTheme.background)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(Color.white.opacity(0.13), lineWidth: 1)
                    }
                    .onChange(of: viewModel.visibleLineCount) { _ in
                        withAnimation(viewModel.animatesPaper ? .easeOut(duration: 0.10) : nil) {
                            proxy.scrollTo("receipt-bottom", anchor: .bottom)
                        }
                    }
                }

                if viewModel.currentReceipt != nil && !viewModel.isPrinting { tearHandle }

                HStack(spacing: 8) {
                    if viewModel.currentReceipt == nil || !viewModel.hasPrintedToday || viewModel.currentReceipt?.isRegisterAnswer == true {
                        dailyButton
                    }
                    askRegisterButton
                }
                terminalActions
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .animation(viewModel.animatesPaper ? .easeInOut(duration: 0.18) : nil, value: viewModel.isPrinting)
        .onAppear {
            viewModel.refreshDay()
            viewModel.updateSystemReduceMotion(systemReduceMotion)
            viewModel.setApplicationActive(scenePhase == .active)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demo-settings") {
                presentedSheet = .settings
            } else if ProcessInfo.processInfo.arguments.contains("-demo-archive") {
                presentedSheet = .archive
            }
            #endif
        }
        .onChange(of: scenePhase) { phase in
            viewModel.setApplicationActive(phase == .active)
            if phase == .active { viewModel.refreshDay() }
        }
        .onChange(of: systemReduceMotion) { viewModel.updateSystemReduceMotion($0) }
        .onOpenURL { url in
            guard url == WidgetSnapshot.dailyURL else { return }
            showDailyReceipt()
        }
        .task(id: reminderDelegate.openDaily) {
            guard reminderDelegate.openDaily else { return }
            showDailyReceipt()
            reminderDelegate.openDaily = false
        }
        .onChange(of: viewModel.profile.settings) { _ in viewModel.saveSettings() }
        .onChange(of: presentedSheet) { sheet in
            if sheet != nil { viewModel.settlePrinting() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            viewModel.refreshDay()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            viewModel.refreshDay()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
            viewModel.refreshSystemLanguage()
        }
        .alert(item: $viewModel.message) { message in
            Alert(
                title: Text(message.title),
                message: Text(message.body),
                dismissButton: .default(Text(language.text(russian: "ПОНЯТНО", english: "OK", ukrainian: "ЗРОЗУМІЛО")))
            )
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .archive:
                ArchiveView(
                    viewModel: viewModel,
                    language: language,
                    onOpen: { receipt in
                        viewModel.openArchivedReceipt(receipt)
                        presentedSheet = nil
                    }
                )
            case .settings:
                SettingsView(viewModel: viewModel)
            case .newYear:
                NavigationStack {
                    FateStorePicker(language: language, selection: Binding(
                        get: { viewModel.profile.settings.fateStore },
                        set: { store in
                            viewModel.selectStore(store)
                            presentedSheet = nil
                        }
                    ), preview: .newYear)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(language.text(russian: "Закрыть", english: "Close", ukrainian: "Закрити")) {
                                presentedSheet = nil
                            }
                        }
                    }
                }
                .preferredColorScheme(.dark)
            case .cancel:
                CancelItemView(
                    receipt: viewModel.currentReceipt,
                    canceledItemIDs: viewModel.canceledItemIDs,
                    language: language,
                    onCancel: { item in
                        viewModel.cancel(item)
                        presentedSheet = nil
                    }
                )
                .presentationDetents([.medium, .large])
            }
        }
        .sheet(item: $receiptToShare) { receipt in
            ReceiptSharePreview(receipt: receipt, language: language, onShare: viewModel.recordShare)
        }
        .environment(\.terminalReduceMotion, viewModel.profile.settings.reduceMotion)
        .environment(\.locale, Locale(identifier: language.localeIdentifier))
    }

    private func showDailyReceipt() {
        askingRegister = false
        presentedSheet = nil
        receiptToShare = nil
        viewModel.openDailyIfAvailable()
    }

    private var topControls: some View {
        HStack {
            Button {
                presentedSheet = .archive
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 42)
            }
            .buttonStyle(TerminalKeyStyle(color: Color(red: 49 / 255, green: 48 / 255, blue: 44 / 255), foreground: OracleTheme.yellow))
            .accessibilityLabel(language.text(russian: "Архив чеков", english: "Receipt archive", ukrainian: "Архів чеків"))

            if festive {
                NewYearGarland(onDark: true).frame(height: 30)
            } else {
                Spacer()
            }

            Button {
                viewModel.printDailyReceipt()
            } label: {
                Image(systemName: "calendar")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 42)
            }
            .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel, foreground: OracleTheme.yellow))
            .disabled(viewModel.isBusy)
            .accessibilityLabel(language.text(russian: "Чек дня", english: "Daily receipt", ukrainian: "Чек дня"))

            if let receipt = viewModel.currentReceipt {
                Button {
                    viewModel.toggleFavorite(receipt)
                } label: {
                    Image(systemName: receipt.isFavorite ? "star.fill" : "star")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 44, height: 42)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel, foreground: OracleTheme.yellow))
                .disabled(viewModel.isBusy)
                .accessibilityLabel(receipt.isFavorite
                    ? language.text(russian: "Убрать из избранного", english: "Remove from favorites", ukrainian: "Вилучити з обраного")
                    : language.text(russian: "Добавить в избранное", english: "Add to favorites", ukrainian: "Додати до обраного"))
            }

            Spacer()

            Button {
                presentedSheet = .settings
            } label: {
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.system(size: 16, weight: .bold))
                    .frame(width: 44, height: 42)
            }
            .buttonStyle(TerminalKeyStyle(color: Color(red: 49 / 255, green: 48 / 255, blue: 44 / 255)))
            .accessibilityLabel(language.text(russian: "Настройки терминала", english: "Terminal settings", ukrainian: "Налаштування термінала"))
        }
        .frame(height: 44)
    }

    private var printerTitle: String {
        let settings = viewModel.profile.settings
        var labels: [String] = []
        if let theme = settings.receiptTheme.resolved(at: Date()) {
            labels.append(theme.title(language: language))
        }
        if settings.supportModeEnabled {
            labels.append(language.text(russian: "Поддержка", english: "Support", ukrainian: "Підтримка"))
        }
        if !labels.isEmpty { return labels.joined(separator: " · ").uppercased() }
        if festive {
            return language.text(russian: "БОНУС · ЧЕК ДНЯ СОХРАНИТСЯ", english: "BONUS · KEEPS YOUR DAILY RECEIPT",
                                 ukrainian: "БОНУС · ЧЕК ДНЯ ЗАЛИШИТЬСЯ")
        }
        return language.text(russian: "ТЕРМИНАЛ ПРЕДСКАЗАНИЙ", english: "FORECAST TERMINAL", ukrainian: "ТЕРМІНАЛ ПЕРЕДБАЧЕНЬ")
    }

    @ViewBuilder private var printerHeader: some View {
        if festive || viewModel.profile.settings.shouldSuggestNewYear() {
            HStack(spacing: 6) {
                Button {
                    if festive { viewModel.printWishReceipt() } else { presentedSheet = .newYear }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "gift.fill").foregroundStyle(OracleTheme.winterGold)
                        VStack(spacing: 2) {
                            Text(festive ? language.wishReceiptTitle : FateStore.newYear.title(language: language))
                                .font(.system(.headline, design: .rounded, weight: .bold))
                            Text(printerTitle)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        if !festive { Image(systemName: "chevron.right").font(.caption) }
                    }
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(TerminalKeyStyle(color: festive ? OracleTheme.winterRed : OracleTheme.winterInk,
                                              foreground: OracleTheme.winterPaper))
                .disabled(viewModel.isBusy)
                .accessibilityIdentifier(festive ? "wish-receipt" : "new-year-preview")
                if !festive {
                    Button(action: viewModel.dismissSeasonSuggestion) {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }
                    .foregroundStyle(.white)
                    .accessibilityLabel(language.text(russian: "Скрыть на этот сезон", english: "Hide for this season",
                                                      ukrainian: "Сховати на цей сезон"))
                }
            }
        } else {
            standardPrinterHeader
        }
    }

    private var standardPrinterHeader: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 8)
                .fill(OracleTheme.panel)
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
            Text(printerTitle)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(viewModel.profile.settings.supportModeEnabled ? OracleTheme.teal : .white)
                .padding(.bottom, 17)
            Capsule()
                .fill(.black.opacity(0.78))
                .frame(height: 6)
                .padding(.horizontal, 20)
                .padding(.bottom, 7)
        }
        .frame(height: 50)
        .accessibilityElement(children: .combine)
    }

    private var dailyButton: some View {
        Button {
            viewModel.printDailyReceipt()
        } label: {
            Text(viewModel.hasPrintedToday
                ? language.text(russian: "ОТКРЫТЬ ЧЕК ДНЯ", english: "OPEN DAILY RECEIPT", ukrainian: "ВІДКРИТИ ЧЕК ДНЯ")
                : language.text(russian: "ПРОБИТЬ ЧЕК ДНЯ", english: "PRINT DAILY RECEIPT", ukrainian: "ПРОБИТИ ЧЕК ДНЯ"))
                .font(.system(size: 14, weight: .black, design: .monospaced))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.red))
        .disabled(viewModel.isBusy)
    }

    private var askRegisterButton: some View {
        Button {
            askingRegister = true
        } label: {
            Label(language.askRegisterTitle.uppercased(), systemImage: "questionmark.circle.fill")
                .font(.system(size: 14, weight: .black, design: .monospaced))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 54)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.teal, foreground: OracleTheme.ink))
        .disabled(viewModel.isBusy)
        .accessibilityLabel(language.askRegisterTitle)
        .accessibilityIdentifier("ask-register")
        .alert(language.askRegisterTitle, isPresented: $askingRegister) {
            Button(language.text(russian: "Пробить ответ", english: "Print answer", ukrainian: "Пробити відповідь")) {
                viewModel.printRegisterAnswer()
            }
            Button(language.text(russian: "Отмена", english: "Cancel", ukrainian: "Скасувати"), role: .cancel) {}
        } message: {
            Text(language.text(
                russian: "Загадай вопрос, на который можно ответить «да» или «нет». Вводить его не нужно.",
                english: "Think of a yes or no question. No need to type it.",
                ukrainian: "Загадай питання, на яке можна відповісти «так» чи «ні». Вводити його не потрібно."
            ) + "\n\n" + language.answerDisclaimer)
        }
    }

    private var terminalActions: some View {
        HStack(spacing: 7) {
            actionButton(
                icon: "xmark",
                label: language.text(russian: "ОХРАНА, ОТМЕНА!", english: "Security, cancel it!", ukrainian: "Охороно, скасування!"),
                color: Color(red: 199 / 255, green: 61 / 255, blue: 50 / 255)
            ) {
                presentedSheet = .cancel
            }
            .disabled(viewModel.currentReceipt?.items.isEmpty != false)
            .opacity(viewModel.currentReceipt?.isRegisterAnswer == true ? 0.4 : 1)

            actionButton(
                icon: "square.and.arrow.up",
                label: language.text(russian: "Поделиться чеком", english: "Share receipt", ukrainian: "Поділитися чеком"),
                color: OracleTheme.yellow,
                foreground: OracleTheme.ink
            ) {
                if let receipt = viewModel.currentReceipt {
                    receiptToShare = viewModel.profile.history.first { $0.id == receipt.id } ?? receipt
                }
            }
            .disabled(viewModel.currentReceipt == nil)

            actionButton(
                icon: "plus",
                label: language.text(russian: "Пробить еще чек", english: "Print another receipt", ukrainian: "Пробити ще чек"),
                color: OracleTheme.green
            ) {
                viewModel.printExtraReceipt()
            }
        }
        .padding(4)
        .background(Color.black.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func actionButton(
        icon: String,
        label: String,
        color: Color,
        foreground: Color = .white,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .black))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
        }
        .buttonStyle(TerminalKeyStyle(color: color, foreground: foreground))
        .disabled(viewModel.isBusy)
        .accessibilityLabel(label)
    }

    private var tearHandle: some View {
        Button {
            viewModel.tearCurrentReceipt()
        } label: {
            VStack(spacing: 4) {
                Label(language.text(russian: "ОТОРВАТЬ ЧЕК", english: "TEAR OFF RECEIPT", ukrainian: "ВІДІРВАТИ ЧЕК"), systemImage: "scissors")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                Text(language.text(russian: "Смахните вбок или нажмите · чек останется в архиве",
                                   english: "Swipe sideways or tap · kept in your archive", ukrainian: "Змахніть убік або натисніть · чек залишиться в архіві"))
                    .font(.system(size: 9, design: .monospaced))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(OracleTheme.yellow)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isBusy)
        .accessibilityHint(language.text(russian: "Снимает бумагу с экрана, не удаляя чек", english: "Removes paper from the screen without deleting the receipt", ukrainian: "Прибирає папір з екрана, не видаляючи чек"))
        .simultaneousGesture(DragGesture(minimumDistance: 15)
            .updating($tearDrag) { value, state, _ in
                if viewModel.animatesPaper && !viewModel.isBusy && abs(value.translation.width) > abs(value.translation.height) * 1.5 {
                    state = max(-110, min(110, value.translation.width))
                }
            }
            .onEnded { value in
                if PrinterInteraction.shouldTear(horizontal: Double(value.translation.width), vertical: Double(value.translation.height), isPrinting: viewModel.isBusy) {
                    viewModel.tearCurrentReceipt()
                }
            })
    }
}
