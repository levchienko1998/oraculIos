import SwiftUI
import UserNotifications

final class ReminderDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var openDaily = false

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        await MainActor.run { openDaily = true }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

@main
struct OraculIOSApp: App {
    @UIApplicationDelegateAdaptor(ReminderDelegate.self) private var reminderDelegate

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(reminderDelegate)
                .preferredColorScheme(.dark)
        }
    }
}
