import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let music = Music()
    private let shelf = Shelf()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var panels: [NotchPanel] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.image = NSImage(resource: .menuBarIcon)
        statusItem.button?.setAccessibilityLabel("Dollop")
        statusItem.menu = NSHostingMenu(rootView: SettingsMenu())
        placePanels()
        NotificationCenter.default.addObserver(
            self, selector: #selector(placePanels),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    /// One for each display.
    @objc private func placePanels() {
        let screens = NSScreen.screens
        while panels.count < screens.count { panels.append(NotchPanel(music: music, shelf: shelf)) }
        while panels.count > screens.count { panels.removeLast().close() }
        for (panel, screen) in zip(panels, screens) { panel.place(on: screen) }
    }
}
