import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let music = Music()
    private let shelf = Shelf()
    private let awake = KeepAwake()
    private let drags = DragWatch()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var panels: [NotchPanel] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.image = NSImage(resource: .menuBarIcon)
        statusItem.button?.setAccessibilityLabel("Dollop")
        statusItem.menu = NSHostingMenu(rootView: SettingsMenu(awake: awake))
        placePanels()
        drags.onShake = { [unowned self] pointer in
            panels.first { $0.home?.frame.contains(pointer) ?? false }?.call(to: pointer)
        }
        drags.onMove = { [unowned self] pointer in
            // Taken somewhere else after all.
            panels.first { $0.spot?.insetBy(dx: -60, dy: -60).contains(pointer) == false }?.goHome()
        }
        drags.onEnd = { [unowned self] in
            guard let panel = panels.first(where: { $0.spot != nil }) else { return }
            Task {
                try? await Task.sleep(for: .seconds(1)) // long enough to see that it is there
                panel.goHome()
            }
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(placePanels),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        if !UserDefaults.standard.bool(forKey: "isWelcomed") {
            UserDefaults.standard.set(true, forKey: "isWelcomed")
            SettingsWindow.open()
        }
    }

    /// Opening Dollop again while it runs, for example from Spotlight.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        SettingsWindow.open()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) { SettingsWindow.close() }

    /// One for each display.
    @objc private func placePanels() {
        let screens = NSScreen.screens
        while panels.count < screens.count { panels.append(NotchPanel(music: music, shelf: shelf, awake: awake, drags: drags)) }
        while panels.count > screens.count { panels.removeLast().close() }
        for (panel, screen) in zip(panels, screens) { panel.place(on: screen) }
    }
}
