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
                            english: "DATA IS STORED ONLY ON THIS DEVICE", ukrainian: "ДАНІ ЗБЕРІГАЮТЬСЯ ЛИШЕ НА ЦЬОМУ ПРИСТРОЇ"
                        ))
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(OracleTheme.muted.opacity(0.72))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                    }
                    .padding(14)
                }
            }
            .navigationTitle(language.text(russian: "НАСТРОЙКИ ТЕРМИНАЛА", english: "TERMINAL SETTINGS", ukrainian: "НАЛАШТУВАННЯ ТЕРМІНАЛА"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(russian: "ГОТОВО", english: "DONE", ukrainian: "ГОТОВО")) {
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
                    title: Text(language.text(russian: "СБРОС ПРОФИЛЯ", english: "RESET PROFILE", ukrainian: "СКИДАННЯ ПРОФІЛЮ")),
                    message: Text(language.text(
                        russian: "Удалить локальные предпочтения кассы? Архив чеков останется на месте.",
                        english: "Remove local register preferences? Your receipt archive will remain intact.", ukrainian: "Видалити локальні вподобання каси? Архів чеків залишиться на місці."
                    )),
                    primaryButton: .destructive(Text(language.text(russian: "СБРОСИТЬ", english: "RESET", ukrainian: "СКИНУТИ"))) {
                        viewModel.resetPersonalization()
                    },
                    secondaryButton: .cancel(Text(language.text(russian: "ОТМЕНА", english: "CANCEL", ukrainian: "СКАСУВАТИ")))
                )
            case .clearArchive:
                Alert(
                    title: Text(language.text(russian: "ОЧИСТКА КАССЫ", english: "CLEAR REGISTER", ukrainian: "ОЧИЩЕННЯ КАСИ")),
                    message: Text(language.text(
                        russian: "Удалить все чеки, избранное, отметки о предсказаниях, коллекцию аномалий и значки? Это действие нельзя отменить.",
                        english: "Delete all receipts, favorites, forecast marks, the anomaly collection and badges? This cannot be undone.",
                        ukrainian: "Видалити всі чеки, обране, відмітки про передбачення, колекцію аномалій і значки? Цю дію неможливо скасувати."
                    )),
                    primaryButton: .destructive(Text(language.text(russian: "ОЧИСТИТЬ", english: "CLEAR", ukrainian: "ОЧИСТИТИ"))) {
                        viewModel.clearArchive()
                    },
                    secondaryButton: .cancel(Text(language.text(russian: "ОТМЕНА", english: "CANCEL", ukrainian: "СКАСУВАТИ")))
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
                Text(language.text(russian: "СЛУЖЕБНОЕ МЕНЮ", english: "SERVICE MENU", ukrainian: "СЛУЖБОВЕ МЕНЮ"))
                    .font(.system(size: 14, weight: .black, design: .monospaced))
                Text(language.text(russian: "ПАРАМЕТРЫ ЛОКАЛЬНОЙ КАССЫ", english: "LOCAL REGISTER OPTIONS", ukrainian: "ПАРАМЕТРИ ЛОКАЛЬНОЇ КАСИ"))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(OracleTheme.muted)
            }
        }
        .foregroundStyle(.white)
    }

    private func themeTitle(_ theme: ReceiptTheme) -> String {
        let title = theme.title(language: language)
        guard theme == .daily, let today = theme.resolved(at: Date()) else { return title }
        return title + " · " + today.title(language: language)
    }

    private var receiptOptions: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                let label = language.text(russian: "Тема чека", english: "Receipt theme", ukrainian: "Тема чека")
                Text(label.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                Picker(label, selection: $viewModel.profile.settings.receiptTheme) {
                    ForEach(ReceiptTheme.allCases) { theme in
                        Text(themeTitle(theme)).tag(theme)
                    }
                }
                .pickerStyle(.menu)
                .tint(OracleTheme.yellow)
                .accessibilityIdentifier("receipt-theme")
                Text(language.text(
                    russian: "Тема меняет позиции и предсказание только в новых чеках. Тема дня меняется в полночь.",
                    english: "Themes change the items and forecast on new receipts only. The daily theme changes at midnight.",
                    ukrainian: "Тема змінює позиції та передбачення лише в нових чеках. Тема дня змінюється опівночі."
                ))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(OracleTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(13)
            divider
            NavigationLink {
                FateStorePicker(language: language, selection: Binding(
                    get: { viewModel.profile.settings.fateStore }, set: viewModel.selectStore
                ))
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(language.storesTitle.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                    HStack {
                        Text(viewModel.profile.settings.fateStore.title(language: language))
                            .font(.system(.body, design: .monospaced))
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                    }
                    .foregroundStyle(OracleTheme.yellow)
                    Text(language.text(
                        russian: "Посмотрите образцы и выберите оформление для новых чеков.",
                        english: "Preview and choose a look for new receipts.",
                        ukrainian: "Переглянь зразки й обери вигляд нових чеків."
                    ))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(OracleTheme.muted)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("fate-stores")
            divider
            terminalToggle(
                language.text(russian: "РЕЖИМ ПОДДЕРЖКИ", english: "SUPPORT MODE", ukrainian: "РЕЖИМ ПІДТРИМКИ"),
                isOn: $viewModel.profile.settings.supportModeEnabled
            )
            .accessibilityIdentifier("support-mode")
            Text(language.text(
                russian: "Только добрые позиции и предсказания. Аномалии и дополнительные предложения на паузе.",
                english: "Only positive items and encouraging forecasts. Anomalies and recommendations are paused.",
                ukrainian: "Лише добрі позиції та підбадьорливі передбачення. Аномалії й додаткові пропозиції на паузі."
            ))
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(OracleTheme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 13)
            .padding(.bottom, 13)
        }
    }

    private var settingsPanel: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                Text(language.text(russian: "ЯЗЫК", english: "LANGUAGE", ukrainian: "МОВА"))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                Picker(
                    language.text(russian: "Язык", english: "Language", ukrainian: "Мова"),
                    selection: Binding<AppLanguage?>(
                        get: { viewModel.profile.settings.language },
                        set: viewModel.changeLanguage
                    )
                ) {
                    Text(language.text(russian: "Системный", english: "System", ukrainian: "Системна"))
                        .tag(Optional<AppLanguage>.none)
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.title).tag(Optional(option))
                    }
                }
                .pickerStyle(.menu)
                .tint(OracleTheme.yellow)
                .accessibilityIdentifier("language-picker")
                Text(language.text(
                    russian: "Меняет интерфейс и новые чеки. Язык сохраненных чеков остается прежним.",
                    english: "Changes the interface and new receipts. Saved receipts keep their original language.",
                    ukrainian: "Змінює інтерфейс і нові чеки. Збережені чеки залишаються мовою оригіналу."
                ))
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(OracleTheme.muted)
            }
            .padding(13)
            divider
            receiptOptions
            divider
            DailyReminderView(viewModel: viewModel)
            divider
            terminalToggle(
                language.text(russian: "ВИБРАЦИЯ КЛАВИШ", english: "KEY HAPTICS", ukrainian: "ВІБРАЦІЯ КЛАВІШ"),
                isOn: $viewModel.profile.settings.vibrationEnabled
            )
            divider
            terminalToggle(
                language.text(russian: "ЗВУК ПРИНТЕРА", english: "PRINTER SOUND", ukrainian: "ЗВУК ПРИНТЕРА"),
                isOn: $viewModel.profile.settings.printerSoundEnabled
            )
            Text(language.text(russian: "Выключен по умолчанию. Учитывает беззвучный режим iPhone.", english: "Off by default. Respects iPhone silent mode.", ukrainian: "Типово вимкнено. Враховує беззвучний режим iPhone."))
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(OracleTheme.muted)
                .padding(.horizontal, 13)
                .padding(.bottom, 10)
            divider
            terminalToggle(
                language.text(russian: "ДОПТОВАРЫ В ЧЕКЕ", english: "RECEIPT RECOMMENDATIONS", ukrainian: "ДОДАТКОВІ ТОВАРИ В ЧЕКУ"),
                isOn: Binding(
                    get: { !viewModel.profile.settings.supportModeEnabled && viewModel.profile.settings.showOffers },
                    set: { viewModel.profile.settings.showOffers = $0 }
                )
            )
            .disabled(viewModel.profile.settings.supportModeEnabled)
            divider
            terminalToggle(
                language.text(russian: "УМЕНЬШИТЬ АНИМАЦИЮ", english: "REDUCE MOTION", ukrainian: "ЗМЕНШИТИ РУХ"),
                isOn: $viewModel.profile.settings.reduceMotion
            )
            divider

            VStack(alignment: .leading, spacing: 9) {
                Text(language.text(russian: "СКОРОСТЬ ПЕЧАТИ", english: "PRINT SPEED", ukrainian: "ШВИДКІСТЬ ДРУКУ"))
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
                    english: "RESET REGISTER PREFERENCES", ukrainian: "СКИНУТИ ВПОДОБАННЯ КАСИ"
                ))
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .buttonStyle(TerminalKeyStyle(color: Color.white.opacity(0.11)))

            Button {
                confirmation = .clearArchive
            } label: {
                Text(language.text(russian: "ОЧИСТИТЬ АРХИВ И КОЛЛЕКЦИЮ", english: "CLEAR ARCHIVE AND COLLECTION", ukrainian: "ОЧИСТИТИ АРХІВ І КОЛЕКЦІЮ"))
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

private extension AppLanguage {
    var storesTitle: String {
        text(russian: "Магазины судьбы", english: "Shops of Fate", ukrainian: "Магазини долі")
    }
}

struct FateStorePicker: View {
    let language: AppLanguage
    @Binding var selection: FateStore
    @State private var preview: FateStore
    @Environment(\.dismiss) private var dismiss

    init(language: AppLanguage, selection: Binding<FateStore>, preview: FateStore? = nil) {
        self.language = language
        _selection = selection
        _preview = State(initialValue: preview ?? selection.wrappedValue)
    }

    var body: some View {
        let sample = preview.preview(language: language)
        ScrollView {
            VStack(spacing: 12) {
                VStack(spacing: 0) {
                    ForEach(FateStore.allCases) { store in
                        Button {
                            preview = store
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: preview == store ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(preview == store ? OracleTheme.yellow : OracleTheme.muted)
                                Text(store.title(language: language))
                                    .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                if store == .newYear {
                                    Image(systemName: "gift.fill").foregroundStyle(OracleTheme.winterGold)
                                        .accessibilityHidden(true)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .frame(minHeight: 46)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(preview == store ? .isSelected : [])
                        .accessibilityIdentifier("store-" + store.rawValue)
                        if store != FateStore.allCases.last { Divider().overlay(OracleTheme.muted.opacity(0.22)) }
                    }
                }
                .foregroundStyle(.white)
                .background(OracleTheme.panel, in: RoundedRectangle(cornerRadius: 10))

                if preview == .newYear {
                    Text(language.text(
                        russian: "Зимние товары и три кассира. Бонусный «Чек желаний» не заменяет чек дня.",
                        english: "Winter items and three cashiers. The bonus Wish receipt doesn't use up your daily receipt.",
                        ukrainian: "Зимові товари й троє касирів. Бонусний «Чек бажань» не замінює чек дня."
                    ))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(OracleTheme.winterGold)
                    .multilineTextAlignment(.center)
                }
                Text(language.text(
                    russian: "Образец не печатается и не попадает в архив.",
                    english: "This sample won’t be printed or saved.",
                    ukrainian: "Зразок не друкується й не потрапляє в архів."
                ))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(OracleTheme.muted)
                .multilineTextAlignment(.center)

                ReceiptPaperView(receipt: sample, visibleLineCount: sample.textLines.count,
                                 offers: [], acceptedOfferIDs: [], interfaceLanguage: language) { _ in }
            }
            .padding(14)
        }
        .background(OracleTheme.background.ignoresSafeArea())
        .navigationTitle(language.storesTitle)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button {
                selection = preview
                dismiss()
            } label: {
                Text(language.text(russian: "ВЫБРАТЬ МАГАЗИН", english: "SELECT SHOP", ukrainian: "ОБРАТИ МАГАЗИН"))
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(TerminalKeyStyle(color: OracleTheme.yellow, foreground: OracleTheme.ink))
            .accessibilityIdentifier("apply-store")
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(OracleTheme.background)
        }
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
                            english: "Choose an item while the senior cashier is not looking.", ukrainian: "Оберіть позицію, поки старший касир не дивиться."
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
                                            ? language.text(russian: "ПОЗИЦИЯ УЖЕ ОТМЕНЕНА", english: "ITEM ALREADY CANCELED", ukrainian: "ПОЗИЦІЮ ВЖЕ СКАСОВАНО")
                                            : language.text(russian: "НАЖАТЬ ДЛЯ СТОРНО", english: "TAP TO VOID ITEM", ukrainian: "НАТИСНУТИ ДЛЯ СТОРНО")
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
            .navigationTitle(language.text(russian: "ОХРАНА, ОТМЕНА!", english: "SECURITY, CANCEL IT!", ukrainian: "ОХОРОНО, СКАСУВАННЯ!"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(russian: "ПЕРЕДУМАЛ", english: "NEVER MIND", ukrainian: "ПЕРЕДУМАВ")) { dismiss() }
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(OracleTheme.red)
                }
            }
        }
        .preferredColorScheme(.light)
    }
}
