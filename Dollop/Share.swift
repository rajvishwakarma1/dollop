import AppKit

/// The apps the share button can send files to, by name or bundle identifier.
enum Share {
    private static let services: KeyValuePairs = [
        "AirDrop": NSSharingService.Name.sendViaAirDrop, "Messages": .composeMessage, "Mail": .composeEmail,
    ]

    /// These don't show up in the share menu of macOS.
    private static let apps = [
        "net.whatsapp.WhatsApp", "ru.keepcoder.Telegram", "org.whispersystems.signal-desktop", "com.hnc.Discord",
        "com.tinyspeck.slackmacgap", "com.microsoft.teams2", "com.pumble.desktop", "org.localsend.localsendApp",
    ]

    static var installed: [String] { services.map(\.key) + chats }
    static var chats: [String] { apps.filter { url(of: $0) != nil } }

    /// Pressing a key in another app needs the Accessibility permission. Since macOS 27.3 that is given for each app.
    static func mayPaste(in apps: [String], asking: Bool = false) -> Bool {
        var options: [String: Any] = ["AXTrustedCheckOptionPrompt": asking]
        if #available(macOS 27.3, *) { options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = apps }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static func name(of app: String) -> String? {
        service(of: app) == nil ? url(of: app)?.deletingPathExtension().lastPathComponent : app
    }

    /// WhatsApp takes pictures, videos, links and text directly, but other files have to be pasted. Chat apps for work
    /// take nothing any other way.
    static func hasToPaste(_ files: [URL], in app: String) -> Bool {
        guard let url = url(of: app), link(with: files, for: app) == nil else { return false }
        return !files.allSatisfy { file in
            var accepts: DarwinBoolean = false
            LSCanURLAcceptURL(file as CFURL, url as CFURL, .viewer, .acceptDefault, &accepts)
            return accepts.boolValue && !Shelf.isClip(file)
        }
    }

    static func send(_ files: [URL], to app: String) {
        if let name = service(of: app), let service = NSSharingService(named: name) {
            // AirDrop doesn't take text, but it does take the file the text is in.
            service.perform(withItems: files.map { file in
                let content = Shelf.content(of: file)
                return service.canPerform(withItems: [content]) ? content : file
            })
        } else if let url = url(of: app) {
            if hasToPaste(files, in: app) {
                pasting?.cancel()
                pasting = Task { await paste(files, into: url) }
            } else {
                let items = link(with: files, for: app).map { [$0] } ?? files
                NSWorkspace.shared.open(items, withApplicationAt: url, configuration: NSWorkspace.OpenConfiguration())
            }
        }
    }

    /// Links and text for WhatsApp, which then asks for the chat.
    private static func link(with files: [URL], for app: String) -> URL? {
        guard app == "net.whatsapp.WhatsApp", files.allSatisfy(Shelf.isClip) else { return nil }
        let text = files.map(Shelf.content).map { ($0 as? URL)?.absoluteString ?? "\($0)" }.joined(separator: "\n")
        return text.addingPercentEncoding(withAllowedCharacters: .alphanumerics).flatMap { URL(string: "whatsapp://send?text=\($0)") }
    }

    private static var pasting: Task<Void, Never>?

    /// Into the chat that is open there, or else the first one the user opens. Sending it is up to them.
    private static func paste(_ files: [URL], into url: URL) async {
        guard let id = Bundle(url: url)?.bundleIdentifier, mayPaste(in: [id], asking: true) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(files.map(Shelf.pasteboardItem))
        guard let app = try? await NSWorkspace.shared.openApplication(at: url, configuration: .init()) else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        // Electron apps only tell what is in their windows when asked to.
        AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        defer { AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanFalse) }
        for _ in 0..<150 { // about half a minute
            guard (try? await Task.sleep(for: .seconds(0.2))) != nil else { return }
            guard app.isActive else { continue }
            // LocalSend takes a paste anywhere in its window, but needs a moment after it starts.
            let isReady = app.bundleIdentifier == "org.localsend.localsendApp"
                ? (app.launchDate ?? .distantPast).timeIntervalSinceNow < -2
                : await isWriting(in: element)
            guard isReady else { continue }
            for isDown in [true, false] {
                let key = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: isDown) // V
                // LocalSend wants to know which ⌘ it is: the left one.
                key?.flags = [.maskCommand, CGEventFlags(rawValue: UInt64(NX_DEVICELCMDKEYMASK))]
                key?.postToPid(app.processIdentifier)
            }
            return
        }
    }

    /// Whether the cursor is in a message. If not, this puts it there, for the next time. Search fields have another role.
    @concurrent nonisolated private static func isWriting(in app: AXUIElement) async -> Bool {
        if let focused = value(kAXFocusedUIElementAttribute, of: app) as! AXUIElement?, isMessage(focused) { return true }
        if let window = value(kAXFocusedWindowAttribute, of: app) as! AXUIElement?, let field = message(in: window) {
            AXUIElementPerformAction(field, kAXPressAction as CFString)
        }
        return false
    }

    /// The last one in the window, because it is below the chat.
    nonisolated private static func message(in element: AXUIElement) -> AXUIElement? {
        if isMessage(element) { return element }
        for child in (value(kAXChildrenAttribute, of: element) as? [AXUIElement] ?? []).reversed() {
            if let message = message(in: child) { return message }
        }
        return nil
    }

    nonisolated private static func isMessage(_ element: AXUIElement) -> Bool {
        value(kAXRoleAttribute, of: element) as? String == kAXTextAreaRole
    }

    nonisolated private static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return value
    }

    private static func service(of app: String) -> NSSharingService.Name? { services.first { $0.key == app }?.value }
    private static func url(of app: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) }
}
