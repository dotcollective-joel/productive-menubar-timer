import SwiftUI

@main
struct ProductiveTimerApp: App {
    @State private var state = AppState()
    @State private var idleMonitor = IdleMonitor()
    @State private var hotkey = GlobalHotkey()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environment(state)
                .frame(width: 380, height: 520)
                .task {
                    await state.bootstrap()
                    if state.hotkeyEnabled {
                        hotkey.register { [state] in
                            Task { await state.handleHotkeyToggle() }
                        }
                    }
                }
        } label: {
            MenuBarLabel(state: state)
        }
        .menuBarExtraStyle(.window)

        Window("Edit time entry", id: WindowID.editEntry) {
            EditEntryWindow()
                .environment(state)
        }
        .defaultSize(width: 420, height: 360)
        .defaultPosition(.center)
        .windowResizability(.contentSize)

        Window("New timer", id: WindowID.newTimer) {
            NewTimerWindow()
                .environment(state)
        }
        .defaultSize(width: 420, height: 440)
        .defaultPosition(.center)
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
                .environment(state)
                .frame(width: 460, height: 380)
        }
    }
}

enum WindowID {
    static let editEntry = "edit-entry"
    static let newTimer = "new-timer"
}

private struct MenuBarLabel: View {
    let state: AppState

    var body: some View {
        let tick = state.clockTick
        let running = state.todayEntries.first(where: { $0.isTracking })

        Group {
            if let running, let started = running.timerStartedAt {
                let liveSeconds = Date().timeIntervalSince(started)
                let totalMinutes = Int((Double(running.minutes * 60) + max(0, liveSeconds)) / 60)
                Text("● \(DurationFormatter.compact(minutes: max(0, totalMinutes)))")
            } else {
                Image(systemName: "timer")
            }
        }
        // SwiftUI's MenuBarExtra caches the status-item rendering; forcing an id change
        // every ~30s makes it pick up the new content.
        .id(tick / 30)
    }
}
