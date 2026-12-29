import SwiftUI

/// The settings run as a second copy of Dollop that ends when its window closes.
/// In the first copy, 13 MB of what SwiftUI loads for the window would stay until the next start.
final class SettingsWindow: NSObject, NSApplicationDelegate {
    static let argument = "--settings"

    private static var running: [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier!).filter { $0 != .current }
    }

    static func open() {
        close() // may be on another desktop
        NSApp.activate()
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [argument]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { settings, _ in
            settings?.activate(from: .current) // only the active app can hand that on
        }
    }

    static func close() { running.forEach { $0.terminate() } }

    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let content = NSHostingController(rootView: SettingsView())
        content.safeAreaRegions = [] // the demo goes up to the top edge
        let window = NSWindow(contentViewController: content)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.title = "Dollop"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        var size = content.view.fittingSize
        size.height = min(size.height, NSScreen.main?.visibleFrame.height ?? size.height) // then it scrolls
        window.setContentSize(size)
        window.center()
        self.window = window

        // Never on screen, but makes ⌘W work.
        let menu = NSMenu()
        menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(withTitle: "File", action: nil, keyEquivalent: "").submenu = menu

        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless() // macOS may refuse to make it the active app
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
