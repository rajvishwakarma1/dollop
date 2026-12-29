import SwiftUI

/// The settings run as a second copy of Dollop that ends when its window closes.
/// In the first copy, 13 MB of what SwiftUI loads for the window would stay until the next start.
final class SettingsWindow: NSObject, NSApplicationDelegate {
    static let argument = "--settings"

    private static var running: [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier!).filter { $0 != .current }
    }

    static func open() {
        if let settings = running.first {
            settings.activate()
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [argument]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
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
        window.setContentSize(content.view.fittingSize)
        window.center()
        self.window = window

        // Never on screen, but makes ⌘W work.
        let menu = NSMenu()
        menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(withTitle: "File", action: nil, keyEquivalent: "").submenu = menu

        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
