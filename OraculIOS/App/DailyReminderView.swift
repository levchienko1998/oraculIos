import SwiftUI
import UserNotifications

enum ReminderStatus {
    case ready, requesting, blocked, failed
}

extension OracleViewModel {
    private static let reminderID = "fiscal-oracle.daily"

    func setReminderEnabled(_ enabled: Bool) {
        if !enabled {
            profile.settings.reminderEnabled = false
            reminderStatus = .ready
        }
        reconcileReminder(requestPermission: enabled)
    }

    func setReminderTime(_ date: Date) {
        profile.settings.reminderTime = ReminderTime(pickerDate: date)
        if profile.settings.reminderEnabled { reconcileReminder() }
    }

    /// Serialize replacements: an in-flight add must finish before a later cancellation.
    func reconcileReminder(requestPermission: Bool = false) {
        guard reminderStatus != .requesting else { return }
        if requestPermission { reminderStatus = .requesting }
        let previous = reminderTask
        previous?.cancel()
        reminderTask = Task { [weak self] in
            await previous?.value
            guard !Task.isCancelled, let self else { return }
            let center = UNUserNotificationCenter.current()
            let ids = [Self.reminderID]
            func remove() {
                center.removePendingNotificationRequests(withIdentifiers: ids)
                center.removeDeliveredNotifications(withIdentifiers: ids)
            }
            let wantsReminder = requestPermission || self.profile.settings.reminderEnabled
            guard wantsReminder || self.reminderStatus == .blocked else {
                remove()
                return
            }
            do {
                if requestPermission {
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
                let content = UNMutableNotificationContent()
                content.title = plan.title
                content.body = plan.body
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: plan.time.components, repeats: true)
                try await center.add(UNNotificationRequest(identifier: Self.reminderID, content: content, trigger: trigger))
                guard !Task.isCancelled else { return }
                self.profile.settings.reminderEnabled = true
                self.reminderStatus = .ready
            } catch {
                guard !Task.isCancelled else { return }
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
            .tint(OracleTheme.yellow)
            .accessibilityIdentifier("reminder-time")
            status
            Divider()
            Label(language.text(
                russian: "ВИДЖЕТ «ЧЕК ДНЯ»", english: "DAILY RECEIPT WIDGET", ukrainian: "ВІДЖЕТ «ЧЕК ДНЯ»"
            ), systemImage: "rectangle.grid.1x2")
            Text(language.text(
                russian: "Добавьте виджет на домашний экран. После печати он покажет предсказание из чека дня до полуночи.",
                english: "Add the widget to your Home Screen. After you print, it shows your daily prediction until midnight.",
                ukrainian: "Додайте віджет на початковий екран. Після друку він показуватиме передбачення з чека дня до опівночі."
            ))
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(OracleTheme.muted)
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 11, weight: .bold, design: .monospaced))
        .disabled(viewModel.reminderStatus == .requesting)
        .padding(13)
    }
}
