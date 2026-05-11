import SwiftUI

/// Top-level Window content for the new-timer flow.
struct NewTimerWindow: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        Group {
            if state.newTimerOpen {
                NewTimerView()
            } else {
                Color.clear
            }
        }
        .frame(minWidth: 380, minHeight: 400)
        .onChange(of: state.newTimerOpen) { _, newValue in
            if !newValue { dismissWindow(id: WindowID.newTimer) }
        }
    }
}
