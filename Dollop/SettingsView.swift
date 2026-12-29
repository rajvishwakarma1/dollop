import ServiceManagement
import SwiftUI

/// Also welcomes someone who opens Dollop for the first time.
struct SettingsView: View {
    @AppStorage("hoverDelay") private var hoverDelay = 0.5
    @AppStorage("usesMusic") private var usesMusic = true
    @AppStorage("usesAwake") private var usesAwake = true
    @AppStorage("usesShelf") private var usesShelf = true
    @AppStorage("keepHours") private var keepHours = 0.0
    @AppStorage("shareApp") private var shareApp = "AirDrop"
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var mayPaste = Share.mayPaste(in: Share.chats)

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Demo().frame(height: 220)
                Form {
                    Section("Permissions") {
                        Toggle(isOn: Binding { opensAtLogin } set: { isOn in
                            try? isOn ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                            opensAtLogin = SMAppService.mainApp.status == .enabled
                        }) {
                            Text("Open at Login")
                            Text("So the notch is always ready.")
                        }
                        if !Share.chats.isEmpty {
                            LabeledContent {
                                if mayPaste {
                                    Label("Allowed", systemImage: "checkmark").foregroundStyle(.secondary)
                                } else {
                                    Button("Allow…") { mayPaste = Share.mayPaste(in: Share.chats, asking: true) }
                                }
                            } label: {
                                Text("Paste in Chats")
                                Text("Apps like \(Share.name(of: Share.chats[0]) ?? "WhatsApp") only take pasted files. Dollop pastes, you press send.")
                            }
                        }
                    }
                    Section("Settings") {
                        Picker("Open on Hover", selection: $hoverDelay) {
                            Text("After 0.3 Seconds").tag(0.3)
                            Text("After 0.5 Seconds").tag(0.5)
                            Text("After 1 Second").tag(1.0)
                            Text("Never").tag(0.0)
                        }
                        Toggle("Music", isOn: $usesMusic)
                        Toggle("Keep Awake", isOn: $usesAwake)
                        Toggle("File Shelf", isOn: $usesShelf)
                        Picker("Keep Files", selection: $keepHours) {
                            Text("Until I Clear Them").tag(0.0)
                            Text("For 1 Hour").tag(1.0)
                            Text("For 4 Hours").tag(4.0)
                            Text("For 12 Hours").tag(12.0)
                            Text("For 1 Day").tag(24.0)
                            Text("For 1 Week").tag(168.0)
                        }
                        .disabled(!usesShelf)
                        Picker("Share Button", selection: $shareApp) {
                            ForEach(Share.installed, id: \.self) { Text(Share.name(of: $0) ?? $0) }
                            Text("Off").tag("")
                        }
                        .disabled(!usesShelf)
                    }
                }
                .formStyle(.grouped)
                .scrollDisabled(true)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 460)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // Both can also change in System Settings.
            opensAtLogin = SMAppService.mainApp.status == .enabled
            mayPaste = Share.mayPaste(in: Share.chats)
        }
    }
}
