import AppKit
import UserNotifications

/// Prévient par une notification macOS quand une nouvelle version sort (une seule fois par version).
/// Un clic dessus installe la mise à jour. Notifications refusées : un message s'affiche sur le bureau.
@MainActor
final class UpdateNotifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = UpdateNotifier()

    /// Installer la mise à jour (branché par AppDelegate)
    var install: () -> Void = {}
    /// Message sur le bureau, quand macOS n'autorise pas les notifications
    var fallback: (String) -> Void = { _ in }

    private static let enabledKey = "updateNotifications"
    private static let lastKey = "updateNotifiedVersion"
    private static let updateID = "mixtape.update"
    private static let testID = "mixtape.update.test"

    var enabled: Bool { UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true }

    /// Une notification doit-elle partir ? Fonction pure, testée.
    nonisolated static func shouldNotify(version: String, last: String?, enabled: Bool) -> Bool {
        guard enabled, !version.isEmpty else { return false }
        guard let last else { return true }
        return Updater.isNewer(version, than: last)
    }

    /// À appeler au lancement. `ask` : demander l'autorisation (macOS ne pose la question qu'une fois).
    func start(ask: Bool) {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        if ask, enabled { center.requestAuthorization(options: [.alert, .sound]) { _, _ in } }
    }

    func setEnabled(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: Self.enabledKey)
        // activée à la main : on montre tout de suite à quoi elle ressemble
        if on { send(id: Self.testID, title: "Mixtape", body: T("Tu seras prévenu à chaque nouvelle version.")) }
    }

    func updateFound(_ version: String) {
        let last = UserDefaults.standard.string(forKey: Self.lastKey)
        guard Self.shouldNotify(version: version, last: last, enabled: enabled) else { return }
        UserDefaults.standard.set(version, forKey: Self.lastKey)
        send(id: Self.updateID, title: T("Nouvelle version disponible : ") + "Mixtape " + version,
             body: T("Clique ici pour l'installer. Mixtape redémarre toute seule."))
    }

    private func send(id: String, title: String, body: String) {
        Task {
            let center = UNUserNotificationCenter.current()
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { fallback(title); return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            do {
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
            } catch {
                fallback(title)
            }
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    /// L'app tourne toujours : sans ça, macOS cacherait la bannière.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let clicked = response.actionIdentifier == UNNotificationDefaultActionIdentifier
        let id = response.notification.request.identifier
        completionHandler()
        guard clicked else { return }
        Task { @MainActor in
            if id == UpdateNotifier.updateID { UpdateNotifier.shared.install() }
        }
    }
}
