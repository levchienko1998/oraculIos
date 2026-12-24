import SwiftUI
import UserNotifications

enum ReminderStatus {
    case ready, requesting, blocked, failed, scheduled, testing, testSent, testFailed
}

private enum ReminderOperation {
    case enable, reconcile, test
}

extension OracleViewModel {
    func setReminderEnabled(_ enabled: Bool) {
        if !enabled {
            profile.settings.reminderEnabled = false
            reminderStatus = .ready
        }
        reconcileReminder(requestPermission: enabled)
    }

    func setReminderTime(_ date: Date) {
        profile.settings.reminderTime = ReminderTime(pickerDate: date)
        if profile.settings.reminderEnabled {
            reminderStatus = .ready
            reconcileReminder()
        }
    }

    func reconcileReminder(requestPermission: Bool = false) {
        guard reminderStatus != .requesting else { return }
        if requestPermission { reminderStatus = .requesting }
        updateReminder(requestPermission ? .enable : .reconcile)
    }

    func sendTestReminder() {
        guard profile.settings.reminderEnabled, reminderStatus != .testing else { return }
        reminderStatus = .testing
        updateReminder(.test)
    }

    /// Serialize operations: an in-flight add must finish before a later cancellation.
    private func updateReminder(_ operation: ReminderOperation) {
        let previous = reminderTask
        if operation != .test { previous?.cancel() }
        reminderTask = Task { [weak self] in
            await previous?.value
            guard !Task.isCancelled, let self else { return }
            let center = UNUserNotificationCenter.current()
            let ids = [ReminderPlan.dailyID, ReminderPlan.testID]
            func remove() {
                center.removePendingNotificationRequests(withIdentifiers: ids)
                center.removeDeliveredNotifications(withIdentifiers: ids)
            }
            let wantsReminder = operation == .enable || self.profile.settings.reminderEnabled
            guard wantsReminder || self.reminderStatus == .blocked else {
                remove()
                return
            }
            do {
                if operation == .enable {
                    _ = try await center.requestAuthorization(options: [.alert, .sound])
                }
                let authorization = await center.notificationSettings().authorizationStatus
                guard !Task.isCancelled else { return }
                guard authorization == .authorized || authorization == .provisional || authorization == .ephemeral else {
                    remove()
                    self.profile.settings.reminderEnabled = false
                    self.reminderStatus = .blocked
                    return
                }
                guard wantsReminder else {
                    self.reminderStatus = .ready
                    return
                }
                var settings = self.profile.settings
                settings.reminderEnabled = true
                guard let plan = ReminderPlan(settings: settings) else { return }
                if operation == .test {
                    try await center.add(plan.request(test: true))
                    if !Task.isCancelled { self.reminderStatus = .testSent }
                    return
                }
                // Leave an existing local calendar trigger alone on foregrounding, even
                // if iOS has delayed presentation. A changed time replaces the same ID.
                let pending = await center.pendingNotificationRequests()
                guard !Task.isCancelled else { return }
                if !pending.contains(where: plan.matchesDailyRequest) {
                    try await center.add(plan.request(test: false))
                }
                guard !Task.isCancelled else { return }
                self.profile.settings.reminderEnabled = true
                self.reminderStatus = .scheduled
            } catch {
                guard !Task.isCancelled else { return }
                if operation == .test {
                    self.reminderStatus = .testFailed
                    return
                }
                remove()
                self.profile.settings.reminderEnabled = false
                self.reminderStatus = .failed
            }
        }
    }
}

struct DailyReminderView: View {
    @ObservedObject var viewModel: OracleViewModel
    @Environment(\.openURL) private var openURL
    private var settings: TerminalSettings { viewModel.profile.settings }
    private var language: AppLanguage { settings.selectedLanguage }

    @ViewBuilder private var status: some View {
        switch viewModel.reminderStatus {
        case .blocked:
            Text(language.text(
                russian: "Разрешите уведомления в iOS и включите напоминание снова.",
                english: "Allow notifications in iOS, then turn the reminder back on.",
                ukrainian: "Дозвольте сповіщення в iOS і ввімкніть нагадування ще раз."
            ))
            Button(language.text(
                russian: "Настройки уведомлений", english: "Notification settings", ukrainian: "Налаштування сповіщень"
            )) {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
            .foregroundStyle(OracleTheme.yellow)
        case .failed:
            Text(language.text(
                russian: "Не удалось сохранить напоминание. Попробуйте ещё раз.",
                english: "Couldn’t schedule the reminder. Try again.",
                ukrainian: "Не вдалося запланувати нагадування. Спробуйте ще раз."
            ))
            .foregroundStyle(OracleTheme.yellow)
        case .ready, .requesting:
            EmptyView()
        case .scheduled, .testing, .testSent, .testFailed:
            if let plan = ReminderPlan(settings: settings) {
                TimelineView(.everyMinute) { _ in
                    if let next = plan.dailyTrigger.nextTriggerDate() {
                        let date = next.formatted(.dateTime.locale(Locale(identifier: language.localeIdentifier))
                            .day().month(.abbreviated).hour().minute())
                        Text(language.text(
                            russian: "Следующее напоминание: ",
                            english: "Next reminder: ",
                            ukrainian: "Наступне нагадування: "
                        ) + date)
                        .font(.system(.caption, design: .monospaced, weight: .semibold))
                        .foregroundStyle(OracleTheme.teal)
                        .accessibilityIdentifier("reminder-next")
                    }
                }
                Button(action: viewModel.sendTestReminder) {
                    Label(language.text(
                        russian: "Проверить уведомления",
                        english: "Test notifications",
                        ukrainian: "Перевірити сповіщення"
                    ), systemImage: "bell.badge")
                    .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.teal.opacity(0.12), foreground: OracleTheme.teal))
                .disabled(viewModel.reminderStatus == .testing)
                .accessibilityIdentifier("reminder-test")
                testFeedback
            }
        }
    }

    private var testFeedback: some View {
        Group {
            if viewModel.reminderStatus == .testFailed {
                Text(language.text(
                    russian: "Не удалось отправить тест. Проверьте настройки уведомлений в iOS.",
                    english: "Couldn’t send the test. Check your iOS notification settings.",
                    ukrainian: "Не вдалося надіслати тест. Перевірте налаштування сповіщень в iOS."
                ))
                .foregroundStyle(OracleTheme.yellow)
            } else if viewModel.reminderStatus == .testSent {
                Text(language.text(
                    russian: "Тест отправлен. Проверьте Центр уведомлений.",
                    english: "Test sent. Check Notification Center.",
                    ukrainian: "Тест надіслано. Перевірте Центр сповіщень."
                ))
                .foregroundStyle(OracleTheme.teal)
            } else {
                Text(language.text(
                    russian: "В режиме фокусирования iOS может отложить показ уведомления.",
                    english: "Focus may delay notifications on iOS.",
                    ukrainian: "У режимі зосередження iOS може відкласти показ сповіщення."
                ))
                .foregroundStyle(OracleTheme.muted)
            }
        }
        .font(.system(.caption, design: .monospaced))
        .fixedSize(horizontal: false, vertical: true)
    }

    private func paletteName(_ palette: WidgetAppearance.Palette) -> String {
        switch palette {
        case .classic: language.text(russian: "Классика", english: "Classic", ukrainian: "Класика")
        case .graphite: language.text(russian: "Графит", english: "Graphite", ukrainian: "Графіт")
        case .ivory: language.text(russian: "Слоновая кость", english: "Ivory", ukrainian: "Слонова кістка")
        case .lavender: language.text(russian: "Лаванда", english: "Lavender", ukrainian: "Лаванда")
        }
    }

    private var widgetControls: some View {
        let now = Date()
        let entry = WidgetSnapshot.Entry(date: now, snapshot: viewModel.profile.widgetSnapshot(at: now))
        let preview = WidgetReceipt(entry: entry, wide: true)
        let colorLabel = language.text(russian: "Цвет виджета", english: "Widget color", ukrainian: "Колір віджета")
        let opacityLabel = language.text(
            russian: "Непрозрачность фона", english: "Background opacity", ukrainian: "Непрозорість фону"
        )
        return VStack(alignment: .leading, spacing: 8) {
            preview
                .frame(maxWidth: 350, minHeight: 150, maxHeight: 150)
                .background { preview.surface }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .frame(maxWidth: .infinity)
                .environment(\.colorScheme, .dark)
                .accessibilityIdentifier("widget-preview")
            HStack {
                Text(colorLabel)
                Spacer(minLength: 0)
                Picker(colorLabel, selection: $viewModel.profile.settings.widgetAppearance.palette) {
                    ForEach(WidgetAppearance.Palette.allCases, id: \.self) { palette in
                        Text(paletteName(palette)).tag(palette)
                    }
                }
                .pickerStyle(.menu)
                .tint(OracleTheme.yellow)
                .accessibilityIdentifier("widget-color")
            }
            Text(opacityLabel)
            Picker(opacityLabel, selection: $viewModel.profile.settings.widgetAppearance.opacity) {
                ForEach(WidgetAppearance.opacitySteps, id: \.self) { percent in
                    Text(verbatim: "\(percent)%").tag(percent)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("widget-opacity")
            Text(language.text(
                russian: "Оформление общее для всех виджетов на домашнем экране. iOS может сохранить системный фон или изменить цвета. На экране блокировки цвета выбирает iOS.",
                english: "This style applies to all Home Screen widgets. iOS may keep a system background or change the colors. Lock Screen colors are set by iOS.",
                ukrainian: "Оформлення спільне для всіх віджетів на початковому екрані. iOS може залишити системний фон або змінити кольори. На замкненому екрані кольори вибирає iOS."
            ))
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(OracleTheme.muted)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { settings.reminderEnabled || viewModel.reminderStatus == .requesting },
                set: viewModel.setReminderEnabled
            )) {
                Label(language.text(
                    russian: "ЕЖЕДНЕВНОЕ НАПОМИНАНИЕ",
                    english: "DAILY REMINDER",
                    ukrainian: "ЩОДЕННЕ НАГАДУВАННЯ"
                ), systemImage: "bell")
            }
            .tint(OracleTheme.yellow)
            .accessibilityIdentifier("daily-reminder")
            DatePicker(
                language.text(russian: "Местное время", english: "Local time", ukrainian: "Місцевий час"),
                selection: Binding(get: { settings.reminderTime.pickerDate }, set: viewModel.setReminderTime),
                displayedComponents: .hourAndMinute
            )
            .environment(\.timeZone, Calendar.fixedClock.timeZone)
            .environment(\.locale, Locale(identifier: language.localeIdentifier))
            .tint(OracleTheme.yellow)
            .accessibilityIdentifier("reminder-time")
            status
            Divider()
            Label(language.text(
                russian: "ВИДЖЕТ «ЧЕК ДНЯ»", english: "DAILY RECEIPT WIDGET", ukrainian: "ВІДЖЕТ «ЧЕК ДНЯ»"
            ), systemImage: "rectangle.grid.1x2")
            Text(language.text(
                russian: "После печати виджет показывает предсказание до полуночи. На экран блокировки можно добавить короткий текст или круглую кнопку для открытия чека.",
                english: "Once printed, your prediction appears until midnight. On the Lock Screen, add a short preview or a circular shortcut to your daily receipt.",
                ukrainian: "Після друку віджет показує передбачення до опівночі. На замкнений екран можна додати короткий текст або круглу кнопку для відкриття чека."
            ))
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(OracleTheme.muted)
            .fixedSize(horizontal: false, vertical: true)
            widgetControls
        }
        .font(.system(size: 11, weight: .bold, design: .monospaced))
        .disabled(viewModel.reminderStatus == .requesting)
        .padding(13)
    }
}
