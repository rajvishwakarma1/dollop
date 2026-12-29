import AppKit

let app = NSApplication.shared
let delegate: NSApplicationDelegate = CommandLine.arguments.contains(SettingsWindow.argument) ? SettingsWindow() : AppDelegate()
app.delegate = delegate
app.run()
