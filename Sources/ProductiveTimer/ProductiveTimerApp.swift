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
        // MenuBarExtra labels can't reliably host TimelineView — live tick is in the popover instead.
        // Here we just swap the icon to indicate something is running.
        let isAnythingRunning = state.todayEntries.contains(where: { $0.isTracking })
        Image(systemName: isAnythingRunning ? "timer.circle.fill" : "timer")
    }
}
