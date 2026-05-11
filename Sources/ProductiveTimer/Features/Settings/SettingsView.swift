import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        TabView {
            accountTab
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
            generalTab
                .tabItem { Label("General", systemImage: "gear") }
        }
        .padding(16)
    }

    private var accountTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let creds = state.credentials {
                LabeledContent("Email", value: creds.email)
                LabeledContent("Organisation ID", value: creds.organizationId)
                LabeledContent("Person ID", value: creds.personId)
                Spacer()
                Button("Sign out", role: .destructive) {
                    Task { await state.signOut() }
                }
            } else {
                Text("Not signed in").foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
    }

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle("Launch at login", isOn: Binding(
                get: { state.launchAtLoginEnabled },
                set: { newValue in
                    state.setLaunchAtLogin(newValue)
                    LaunchAtLogin.set(enabled: newValue)
                }
            ))

            Toggle("Global hotkey (⌥⌘T to toggle running timer)", isOn: Binding(
                get: { state.hotkeyEnabled },
                set: { state.setHotkeyEnabled($0) }
            ))

            HStack {
                Text("Idle threshold")
                Spacer()
                Stepper("\(state.idleThresholdMinutes) min",
                        value: Binding(
                            get: { state.idleThresholdMinutes },
                            set: { state.setIdleThresholdMinutes($0) }
                        ),
                        in: 1...60)
            }

            Spacer()
        }
        .padding(12)
    }
}
