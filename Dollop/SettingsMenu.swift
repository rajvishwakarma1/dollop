import SwiftUI

/// Opens from the menu bar, and with a right-click on the notch.
struct SettingsMenu: View {
    @Bindable var awake: KeepAwake
    @AppStorage("usesAwake") private var usesAwake = true

    var body: some View {
        if usesAwake { choices }
        Button("Settings…") { SettingsWindow.open() }
            .keyboardShortcut(",")
        Button("Quit Dollop") { NSApp.terminate(nil) }
    }

    @ViewBuilder private var choices: some View {
        Picker(selection: $awake.hours) {
            Text("Off").tag(nil as Double?)
            Text("Until I Turn It Off").tag(0.0 as Double?)
            Text("For 1 Hour").tag(1.0 as Double?)
            Text("For 2 Hours").tag(2.0 as Double?)
            Text("For 4 Hours").tag(4.0 as Double?)
            Text("For 8 Hours").tag(8.0 as Double?)
        } label: {
            if let timeLeft = awake.timeLeft { Text("Keep Awake (\(timeLeft))") } else { Text("Keep Awake") }
        }
        .pickerStyle(.menu)
        Divider()
    }
}
