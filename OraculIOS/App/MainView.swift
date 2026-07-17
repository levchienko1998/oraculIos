import SwiftUI

private enum PresentedSheet: String, Identifiable {
    case archive
    case settings
    case cancel

    var id: String { rawValue }
}

struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

struct MainView: View {
    @StateObject private var viewModel = OracleViewModel()
    @State private var presentedSheet: PresentedSheet?
    @State private var sharePayload: SharePayload?

    private var language: AppLanguage { viewModel.profile.settings.selectedLanguage }

    var body: some View {
        ZStack {
            OracleTheme.background.ignoresSafeArea()
            VStack(spacing: 10) {
                topControls
                Text(language.text(russian: "ФИСКАЛЬНЫЙ ОРАКУЛ", english: "FISCAL ORACLE"))
                    .font(.system(size: 21, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.8)

                if viewModel.isPrinting {
                    Text(language.text(
                        russian: "ПЕЧАТЬ · НЕ ВЫКЛЮЧАТЬ ТЕРМИНАЛ",
                        english: "PRINTING · DO NOT TURN OFF TERMINAL"
                    ))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(OracleTheme.muted)
                        .transition(.opacity)
                }

                printerHeader

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        Group {
                            if let receipt = viewModel.currentReceipt {
                                ReceiptPaperView(
                                    receipt: receipt,
                                    visibleLineCount: viewModel.visibleLineCount,
                                    canceledItemIDs: viewModel.canceledItemIDs,
                                    offers: viewModel.offers,
                                    acceptedOfferIDs: viewModel.acceptedOfferIDs,
                                    interfaceLanguage: language,
                                    onAcceptOffer: viewModel.accept
                                )
                            } else {
                                BlankReceiptView(language: language)
                            }
                        }
                        .id("receipt-bottom")
                        .padding(.horizontal, 4)
                    }
                    .background {
                        RoundedRectangle(cornerRadius: 7)
                            .fill(OracleTheme.background)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(Color.white.opacity(0.13), lineWidth: 1)
                    }
                    .onChange(of: viewModel.visibleLineCount) { _ in
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo("receipt-bottom", anchor: .bottom)
                        }
                    }
                }

                if viewModel.currentReceipt == nil {
                    dailyButton
                } else {
                    terminalActions
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .animation(.easeInOut(duration: 0.18), value: viewModel.isPrinting)
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demo-settings") {
                presentedSheet = .settings
            } else if ProcessInfo.processInfo.arguments.contains("-demo-archive") {
                presentedSheet = .archive
            }
            #endif
        }
        .alert(item: $viewModel.message) { message in
            Alert(
                title: Text(message.title),
                message: Text(message.body),
                dismissButton: .default(Text(language.text(russian: "ПОНЯТНО", english: "OK")))
            )
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .archive:
                ArchiveView(
                    profile: viewModel.profile,
                    language: language,
                    onOpen: { receipt in
                        viewModel.openArchivedReceipt(receipt)
                        presentedSheet = nil
                    },
                    onShare: makeSharePayload
                )
            case .settings:
                SettingsView(viewModel: viewModel)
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
        .sheet(item: $sharePayload) { payload in
            ShareSheet(items: payload.items)
        }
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
            .accessibilityLabel(language.text(russian: "Архив чеков", english: "Receipt archive"))

            Spacer()

            Button {
                presentedSheet = .settings
            } label: {
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.system(size: 16, weight: .bold))
                    .frame(width: 44, height: 42)
            }
            .buttonStyle(TerminalKeyStyle(color: Color(red: 49 / 255, green: 48 / 255, blue: 44 / 255)))
            .accessibilityLabel(language.text(russian: "Настройки терминала", english: "Terminal settings"))
        }
        .frame(height: 44)
    }

    private var printerHeader: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 8)
                .fill(OracleTheme.panel)
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
            Text(language.text(russian: "ТЕРМИНАЛ ПРЕДСКАЗАНИЙ", english: "FORECAST TERMINAL"))
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(.bottom, 17)
            Capsule()
                .fill(.black.opacity(0.78))
                .frame(height: 6)
                .padding(.horizontal, 20)
                .padding(.bottom, 7)
        }
        .frame(height: 50)
        .accessibilityHidden(true)
    }

    private var dailyButton: some View {
        Button {
            viewModel.printDailyReceipt()
        } label: {
            Text(language.text(russian: "ПРОБИТЬ ЧЕК ДНЯ", english: "PRINT DAILY RECEIPT"))
                .font(.system(size: 15, weight: .black, design: .monospaced))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.red))
        .disabled(viewModel.isPrinting)
    }

    private var terminalActions: some View {
        HStack(spacing: 7) {
            actionButton(
                icon: "xmark",
                label: language.text(russian: "ОХРАНА, ОТМЕНА!", english: "Security, cancel it!"),
                color: Color(red: 199 / 255, green: 61 / 255, blue: 50 / 255)
            ) {
                presentedSheet = .cancel
            }

            actionButton(
                icon: "square.and.arrow.up",
                label: language.text(russian: "Поделиться чеком", english: "Share receipt"),
                color: OracleTheme.yellow,
                foreground: OracleTheme.ink
            ) {
                if let receipt = viewModel.currentReceipt { share(receipt) }
            }

            actionButton(
                icon: "plus",
                label: language.text(russian: "Пробить еще чек", english: "Print another receipt"),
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
        .disabled(viewModel.isPrinting)
        .accessibilityLabel(label)
    }

    private func share(_ receipt: ReceiptDocument) {
        sharePayload = makeSharePayload(receipt)
    }

    private func makeSharePayload(_ receipt: ReceiptDocument) -> SharePayload {
        viewModel.recordShare(of: receipt)
        let image = ReceiptImageRenderer.render(receipt)
        return SharePayload(items: [image, receipt.plainText])
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
