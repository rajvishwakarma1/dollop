import AppKit

/// The apps the share button can send files to, by name or bundle identifier.
enum Share {
    private static let services: KeyValuePairs = [
        "AirDrop": NSSharingService.Name.sendViaAirDrop, "Messages": .composeMessage, "Mail": .composeEmail,
    ]

    /// These don't show up in the share menu of macOS.
    private static let chatApps = [
        "net.whatsapp.WhatsApp", "ru.keepcoder.Telegram", "org.whispersystems.signal-desktop", "com.hnc.Discord",
        "com.tinyspeck.slackmacgap", "com.microsoft.teams2", "com.pumble.desktop",
    ]

    static var installed: [String] { services.map(\.key) + chatApps.filter { url(of: $0) != nil } }

    static func name(of app: String) -> String? {
        service(of: app) == nil ? url(of: app)?.deletingPathExtension().lastPathComponent : app
    }

    /// WhatsApp takes pictures and videos directly, but other files have to be pasted.
    static func canOpen(_ files: [URL], in app: String) -> Bool {
        guard let url = url(of: app) else { return true }
        return files.allSatisfy { NSWorkspace.shared.urlsForApplications(toOpen: $0).contains(url) }
    }

    static func send(_ files: [URL], to app: String) {
        if let service = service(of: app) {
            NSSharingService(named: service)?.perform(withItems: files)
        } else if let url = url(of: app) {
            if canOpen(files, in: app) {
                NSWorkspace.shared.open(files, withApplicationAt: url, configuration: NSWorkspace.OpenConfiguration())
            } else {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.writeObjects(files as [NSURL])
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        }
    }

    private static func service(of app: String) -> NSSharingService.Name? { services.first { $0.key == app }?.value }
    private static func url(of app: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) }
}
