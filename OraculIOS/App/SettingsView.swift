import SwiftUI

private enum SettingsConfirmation: String, Identifiable {
    case resetProfile
    case clearArchive

    var id: String { rawValue }
}

struct SettingsView: View {
    @ObservedObject var viewModel: OracleViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmation: SettingsConfirmation?

    private var language: AppLanguage { viewModel.profile.settings.selectedLanguage }

    var body: some View {
        NavigationStack {
            ZStack {
                OracleTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        settingsHeader
                        settingsPanel
                        destructivePanel
                        Text(language.text(
                            russian: "ДАННЫЕ ХРАНЯТСЯ ТОЛЬКО НА ЭТОМ УСТРОЙСТВЕ",
                            english: "DATA IS STORED ONLY ON THIS DEVICE"
                        ))
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(OracleTheme.muted.opacity(0.72))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                    }
                    .padding(14)
                }
            }
            .navigationTitle(language.text(russian: "НАСТРОЙКИ ТЕРМИНАЛА", english: "TERMINAL SETTINGS"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(russian: "ГОТОВО", english: "DONE")) {
                        viewModel.saveSettings()
                        dismiss()
                    }
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .foregroundStyle(OracleTheme.green)
                }
            }
        }
        .onDisappear { viewModel.saveSettings() }
        .alert(item: $confirmation) { action in
            switch action {
            case .resetProfile:
                Alert(
                    title: Text(language.text(russian: "СБРОС ПРОФИЛЯ", english: "RESET PROFILE")),
                    message: Text(language.text(
                        russian: "Удалить локальные предпочтения кассы? Архив чеков останется на месте.",
                        english: "Remove local register preferences? Your receipt archive will remain intact."
                    )),
                    primaryButton: .destructive(Text(language.text(russian: "СБРОСИТЬ", english: "RESET"))) {
                        viewModel.resetPersonalization()
                    },
                    secondaryButton: .cancel(Text(language.text(russian: "ОТМЕНА", english: "CANCEL")))
                )
            case .clearArchive:
                Alert(
                    title: Text(language.text(russian: "ОЧИСТКА КАССЫ", english: "CLEAR REGISTER")),
                    message: Text(language.text(
                        russian: "Удалить все сохраненные чеки, включая избранное, и прогресс реестра аномалий? Отменить эту операцию нельзя.",
                        english: "Delete every saved receipt, including favorites, and all anomaly progress? This cannot be undone."
                    )),
                    primaryButton: .destructive(Text(language.text(russian: "ОЧИСТИТЬ", english: "CLEAR"))) {
                        viewModel.clearArchive()
                    },
                    secondaryButton: .cancel(Text(language.text(russian: "ОТМЕНА", english: "CANCEL")))
                )
            }
        }
    }

    private var settingsHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: "wrench.and.screwdriver.fill")
                .font(.system(size: 25, weight: .bold))
                .foregroundStyle(OracleTheme.yellow)
            VStack(alignment: .leading, spacing: 3) {
                Text(language.text(russian: "СЛУЖЕБНОЕ МЕНЮ", english: "SERVICE MENU"))
                    .font(.system(size: 14, weight: .black, design: .monospaced))
                Text(language.text(russian: "ПАРАМЕТРЫ ЛОКАЛЬНОЙ КАССЫ", english: "LOCAL REGISTER OPTIONS"))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(OracleTheme.muted)
            }
        }
        .foregroundStyle(.white)
    }

    private var settingsPanel: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                Text(language.text(russian: "ЯЗЫК", english: "LANGUAGE"))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                Picker(
                    language.text(russian: "Язык", english: "Language"),
                    selection: Binding(
                        get: { viewModel.profile.settings.selectedLanguage },
                        set: viewModel.changeLanguage
                    )
                ) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(13)
            divider
            terminalToggle(
                language.text(russian: "ВИБРАЦИЯ КЛАВИШ", english: "KEY HAPTICS"),
                isOn: $viewModel.profile.settings.vibrationEnabled
            )
            divider
            terminalToggle(
                language.text(russian: "ДОПТОВАРЫ В ЧЕКЕ", english: "RECEIPT RECOMMENDATIONS"),
                isOn: $viewModel.profile.settings.showOffers
            )
            divider
            terminalToggle(
                language.text(russian: "УМЕНЬШИТЬ АНИМАЦИЮ", english: "REDUCE MOTION"),
                isOn: $viewModel.profile.settings.reduceMotion
            )
            divider

            VStack(alignment: .leading, spacing: 9) {
                Text(language.text(russian: "СКОРОСТЬ ПЕЧАТИ", english: "PRINT SPEED"))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                HStack(spacing: 6) {
                    ForEach(PrintSpeed.allCases) { speed in
                        Button {
                            viewModel.profile.settings.printSpeed = speed
                        } label: {
                            Text(speed.title(language: language))
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                        }
                        .buttonStyle(TerminalKeyStyle(
                            color: viewModel.profile.settings.printSpeed == speed ? OracleTheme.yellow : Color.white.opacity(0.09),
                            foreground: viewModel.profile.settings.printSpeed == speed ? OracleTheme.ink : .white
                        ))
                    }
                }
            }
            .padding(13)
        }
        .foregroundStyle(.white)
        .background(OracleTheme.panel)
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.13), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var destructivePanel: some View {
        VStack(spacing: 9) {
            Button {
                confirmation = .resetProfile
            } label: {
                Text(language.text(
                    russian: "СБРОСИТЬ ПРЕДПОЧТЕНИЯ КАССЫ",
                    english: "RESET REGISTER PREFERENCES"
                ))
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .buttonStyle(TerminalKeyStyle(color: Color.white.opacity(0.11)))

            Button {
                confirmation = .clearArchive
            } label: {
                Text(language.text(russian: "ОЧИСТИТЬ АРХИВ И РЕЕСТР", english: "CLEAR ARCHIVE AND REGISTRY"))
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .buttonStyle(TerminalKeyStyle(color: Color(red: 199 / 255, green: 61 / 255, blue: 50 / 255)))
        }
    }

    private func terminalToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
        }
        .tint(OracleTheme.yellow)
        .padding(13)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.horizontal, 13)
    }
}

struct CancelItemView: View {
    let receipt: ReceiptDocument?
    let canceledItemIDs: Set<UUID>
    let language: AppLanguage
    let onCancel: (ReceiptItem) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                OracleTheme.paper.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 9) {
                        Text(language.text(
                            russian: "Выберите позицию, пока старший кассир не смотрит.",
                            english: "Choose an item while the senior cashier is not looking."
                        ))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(OracleTheme.ink.opacity(0.62))
                            .multilineTextAlignment(.center)
                            .padding(.bottom, 5)

                        ForEach(receipt?.items ?? []) { item in
                            Button {
                                onCancel(item)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("1 x \(item.displayName)    \(item.price)")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        Text(canceledItemIDs.contains(item.id)
                                            ? language.text(russian: "ПОЗИЦИЯ УЖЕ ОТМЕНЕНА", english: "ITEM ALREADY CANCELED")
                                            : language.text(russian: "НАЖАТЬ ДЛЯ СТОРНО", english: "TAP TO VOID ITEM")
                                        )
                                            .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                                            .foregroundStyle(OracleTheme.red)
                                    }
                                    Spacer()
                                    Image(systemName: canceledItemIDs.contains(item.id) ? "checkmark.circle.fill" : "xmark.circle")
                                        .foregroundStyle(OracleTheme.red)
                                }
                                .foregroundStyle(OracleTheme.ink)
                                .padding(12)
                                .background(Color.black.opacity(0.035))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(OracleTheme.ink.opacity(0.18), lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(canceledItemIDs.contains(item.id))
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(language.text(russian: "ОХРАНА, ОТМЕНА!", english: "SECURITY, CANCEL IT!"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(russian: "ПЕРЕДУМАЛ", english: "NEVER MIND")) { dismiss() }
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(OracleTheme.red)
                }
            }
        }
        .preferredColorScheme(.light)
    }
}
