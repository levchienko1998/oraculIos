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
                    get: { viewModel.storeSelection }, set: viewModel.selectStore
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
                isOn: Binding(get: { viewModel.profile.settings.printerSoundEnabled }, set: viewModel.setPrinterSound)
            )
            .accessibilityIdentifier("printer-sound")
            Text(language.text(
                russian: "При включении прозвучит образец. Если тихо, проверь громкость медиа и беззвучный режим iPhone.",
                english: "Turn on to hear a sample. If you hear nothing, check media volume and Silent mode on your iPhone.",
                ukrainian: "Після ввімкнення почуєш зразок. Якщо звуку немає, перевір гучність медіа й беззвучний режим iPhone."
            ))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(OracleTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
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
                        .accessibilityAddTraits(viewModel.profile.settings.printSpeed == speed ? .isSelected : [])
                        .accessibilityIdentifier("speed-" + speed.rawValue)
                    }
                }
                Text(motionExplanation)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(OracleTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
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

    private var motionExplanation: String {
        if viewModel.systemReduceMotion {
            return language.text(
                russian: "На iPhone включено «Уменьшение движения». Чек появится сразу при любой скорости.",
                english: "Reduce Motion is on in iOS. Receipts appear instantly at any speed.",
                ukrainian: "На iPhone ввімкнено «Зменшення руху». Чек з’явиться одразу за будь-якої швидкості."
            )
        }
        return viewModel.animatesPaper
            ? language.text(russian: "Чек печатается по строкам.", english: "Receipts print line by line.", ukrainian: "Чек друкується по рядках.")
            : language.text(russian: "Чек появится сразу, без анимации.", english: "Receipts appear instantly, without animation.", ukrainian: "Чек з’явиться одразу, без анімації.")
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

extension AppLanguage {
    var cancelItemTitle: String {
        text(russian: "Отменить товар", english: "Cancel item", ukrainian: "Скасувати товар")
    }

    var storesTitle: String {
        text(russian: "Магазины судьбы", english: "Shops of Fate", ukrainian: "Магазини долі")
    }
}

struct FateStorePicker: View {
    let language: AppLanguage
    @Binding var selection: FateStore?
    @State private var preview: FateStore?
    private let choices: [FateStore?] = [nil] + FateStore.allCases.map(Optional.some)
    @Environment(\.dismiss) private var dismiss

    init(language: AppLanguage, selection: Binding<FateStore?>) {
        self.language = language
        _selection = selection
        _preview = State(initialValue: selection.wrappedValue)
    }

    var body: some View {
        let effective = preview ?? TerminalSettings().fateStore
        let sample = effective.preview(language: language)
        ScrollView {
            VStack(spacing: 12) {
                VStack(spacing: 0) {
                    ForEach(choices, id: \.self) { store in
                        Button {
                            preview = store
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: preview == store ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(preview == store ? OracleTheme.yellow : OracleTheme.muted)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(store?.title(language: language) ?? language.text(
                                        russian: "По сезону", english: "Seasonal auto", ukrainian: "За сезоном"
                                    ))
                                    .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                                    if store == nil {
                                        Text(language.text(
                                            russian: "С 1 декабря по 14 января — Новогодняя лавка, в остальное время — классический магазин.",
                                            english: "Dec 1–Jan 14: New Year Shop. Otherwise: Classic.",
                                            ukrainian: "З 1 грудня до 14 січня — Новорічна крамниця, решту часу — класичний магазин."
                                        ))
                                        .font(.caption)
                                        .foregroundStyle(OracleTheme.muted)
                                    }
                                }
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
                        .accessibilityIdentifier("store-" + (store?.rawValue ?? "auto"))
                        if store != FateStore.allCases.last { Divider().overlay(OracleTheme.muted.opacity(0.22)) }
                    }
                }
                .foregroundStyle(.white)
                .background(OracleTheme.panel, in: RoundedRectangle(cornerRadius: 10))

                if effective == .newYear {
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
    let receipt: ReceiptDocument
    let language: AppLanguage
    let onCancel: (ReceiptItem) -> Void

    @Environment(\.dismiss) private var dismiss
    private var palette: ReceiptPalette { ReceiptPalette(kind: receipt.kind, imprint: receipt.storeImprint) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 9) {
                    Text(language.text(
                        russian: "Нажми на товар, чтобы вычеркнуть его из чека. Вернуть его не получится.",
                        english: "Tap an item to cross it off the receipt. This can’t be undone.",
                        ukrainian: "Натисни на товар, щоб викреслити його з чека. Повернути його не вийде."
                    ))
                    .font(.system(.subheadline, design: .rounded))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 6)

                    ForEach(receipt.items) { item in
                        itemButton(item)
                    }
                }
                .foregroundStyle(palette.ink)
                .padding(16)
            }
            .background(palette.paper.ignoresSafeArea())
            .navigationTitle(language.cancelItemTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(russian: "Закрыть", english: "Close", ukrainian: "Закрити")) { dismiss() }
                        .foregroundStyle(palette.ink)
                }
            }
        }
        .preferredColorScheme(.light)
    }

    private func itemButton(_ item: ReceiptItem) -> some View {
        let canceled = receipt.canceledItemIDs.contains(item.id)
        let action = canceled
            ? language.text(russian: "Уже отменено", english: "Already canceled", ukrainian: "Уже скасовано")
            : language.cancelItemTitle
        return Button {
            onCancel(item)
        } label: {
            HStack(spacing: 10) {
                Text(item.displayName)
                    .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .strikethrough(canceled)
                Spacer(minLength: 0)
                Image(systemName: canceled ? "checkmark" : "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 32, height: 32)
                    .foregroundStyle(canceled ? palette.ink : OracleTheme.winterRed)
                    .background(canceled ? palette.ink.opacity(0.08) : OracleTheme.red.opacity(0.13), in: Circle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 54)
            .background(Color.white.opacity(canceled ? 0.35 : 0.9), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.ink.opacity(0.12)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(canceled)
        .accessibilityLabel("\(action): \(item.displayName)")
        .accessibilityIdentifier("cancel-row-" + item.id.uuidString)
    }
}
