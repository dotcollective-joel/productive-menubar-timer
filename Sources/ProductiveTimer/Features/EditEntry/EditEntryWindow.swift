import SwiftUI

/// Top-level Window content for editing a time entry. Reads target from AppState.
struct EditEntryWindow: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var cached: TimeEntry?

    var body: some View {
        Group {
            if let entry = cached ?? state.editingEntry {
                EditEntryView(entry: entry)
            } else {
                Color.clear
            }
        }
        .frame(minWidth: 380, minHeight: 320)
        .onAppear { cached = state.editingEntry }
        .onChange(of: state.editingEntry) { _, newValue in
            if let newValue {
                cached = newValue
            } else {
                dismissWindow(id: WindowID.editEntry)
            }
        }
    }
}
