import AppKit
import FerahCore
@preconcurrency import UserNotifications

/// Disk kritik seviyeye düştüğünde macOS bildirimi gösterir.
/// Yalnızca paketlenmiş .app içinde çalışır (komut satırından çalıştırılan
/// derlemelerde bildirim merkezi kullanılamaz).
@MainActor
final class LowSpaceNotifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = LowSpaceNotifier()

    private let policy = LowSpaceAlertPolicy()
    private let defaults = UserDefaults.standard

    var isAvailable: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    func setUp() {
        guard isAvailable else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    private var state: LowSpaceAlertPolicy.State {
        get {
            LowSpaceAlertPolicy.State(
                lastAlert: defaults.object(forKey: "lowSpaceLastAlert") as? Date,
                recoveredSinceAlert: defaults.object(forKey: "lowSpaceRecovered") as? Bool ?? true
            )
        }
        set {
            defaults.set(newValue.lastAlert, forKey: "lowSpaceLastAlert")
            defaults.set(newValue.recoveredSinceAlert, forKey: "lowSpaceRecovered")
        }
    }

    /// Her disk ölçümünden sonra çağrılır.
    func check(_ disk: DiskInfo, reclaimable: Int64?) {
        guard isAvailable, AppModel.shared.settings.lowSpaceAlerts else { return }
        var current = state
        let shouldAlert = policy.evaluate(disk.level, state: &current)
        state = current
        guard shouldAlert else { return }
        post(available: disk.available, reclaimable: reclaimable)
    }

    /// Ayarlardan uyarılar açıldığında izni önceden ister.
    func requestPermission() {
        guard isAvailable else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func post(available: Int64, reclaimable: Int64?) {
        let content = UNMutableNotificationContent()
        content.title = "Diskin dolmak üzere"
        if let reclaimable, reclaimable >= 1_000_000_000 {
            content.body = "Yalnızca \(Format.bytes(available)) boş alan kaldı. Ferah güvenle açılabilecek \(Format.bytes(reclaimable)) buldu."
        } else {
            content.body = "Yalnızca \(Format.bytes(available)) boş alan kaldı. Neyin güvenle silinebileceğine bakmak için tıkla."
        }
        if let days = AppModel.shared.history.daysUntilFull(available: available, now: Date()), days <= 30 {
            content.body += " Bu hızla yaklaşık \(days) günde dolacak."
        }
        content.sound = .default
        let request = UNNotificationRequest(identifier: "ferah.low-space", content: content, trigger: nil)
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            center.add(request)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            let model = AppModel.shared
            model.section = .cleanup
            model.openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
