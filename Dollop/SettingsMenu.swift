import ServiceManagement
import SwiftUI

/// Opens from the menu bar, and with a right-click on the notch.
struct SettingsMenu: View {
    @AppStorage("hoverDelay") private var hoverDelay = 0.5
    @AppStorage("keepHours") private var keepHours = 0.0
    @AppStorage("shareApp") private var shareApp = "AirDrop"
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var awakeHours = KeepAwake.hours

    var body: some View {
        Picker("Keep Awake", selection: Binding { awakeHours } set: { KeepAwake.hours = $0 }) {
            Text("Off").tag(nil as Double?)
            Text("Until I Turn It Off").tag(0.0 as Double?)
            Text("For 1 Hour").tag(1.0 as Double?)
            Text("For 2 Hours").tag(2.0 as Double?)
            Text("For 5 Hours").tag(5.0 as Double?)
        }
        .pickerStyle(.menu)
        Divider()
        Picker("Open on Hover", selection: $hoverDelay) {
            Text("After 0.3 Seconds").tag(0.3)
            Text("After 0.5 Seconds").tag(0.5)
            Text("After 1 Second").tag(1.0)
            Text("Never").tag(0.0)
        }
        .pickerStyle(.menu)
        Picker("Keep Files", selection: $keepHours) {
            Text("Until I Clear Them").tag(0.0)
            Text("For 1 Hour").tag(1.0)
            Text("For 4 Hours").tag(4.0)
            Text("For 12 Hours").tag(12.0)
            Text("For 1 Day").tag(24.0)
            Text("For 1 Week").tag(168.0)
        }
        .pickerStyle(.menu)
        Picker("Share Button", selection: $shareApp) {
            ForEach(Share.installed, id: \.self) { Text(Share.name(of: $0) ?? $0) }
            Text("Off").tag("")
        }
        .pickerStyle(.menu)
        Toggle("Open at Login", isOn: Binding { opensAtLogin } set: { isOn in
            try? isOn ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
        })
        .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { _ in
            opensAtLogin = SMAppService.mainApp.status == .enabled // can also change in System Settings
            awakeHours = KeepAwake.hours // ends by itself
        }
        Divider()
        Button("Quit Dollop") { NSApp.terminate(nil) }
    }
}
