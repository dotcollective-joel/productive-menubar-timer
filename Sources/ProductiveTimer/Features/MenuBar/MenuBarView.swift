import SwiftUI

struct MenuBarView: View {
    @Environment(AppState.self) private var state
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            if state.credentials == nil {
                OnboardingView()
            } else {
                header
                Divider()
                content
                Divider()
                footer
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func showNewTimer() {
        state.newTimerOpen = true
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: WindowID.newTimer)
    }

    private func showEdit(_ entry: TimeEntry) {
        state.editingEntry = entry
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: WindowID.editEntry)
    }

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Today").font(.headline)
                Text(Date(), format: .dateTime.weekday(.wide).month().day())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await state.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .disabled(state.loading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var content: some View {
        Group {
            if state.loading && state.todayEntries.isEmpty {
                ProgressView().frame(maxHeight: .infinity)
            } else if let error = state.lastError {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                    Text(error).font(.caption).multilineTextAlignment(.center)
                    Button("Retry") { Task { await state.refresh() } }
                }
                .padding()
                .frame(maxHeight: .infinity)
            } else if state.todayEntries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray").foregroundStyle(.secondary).font(.title2)
                    Text("No entries logged today")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Start a timer") { showNewTimer() }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
                .frame(maxHeight: .infinity)
            } else {
                TodayListView(onEdit: { showEdit($0) })
            }
        }
    }

    private var footer: some View {
        HStack {
            Button {
                showNewTimer()
            } label: {
                Label("New timer", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                NSApp.activate(ignoringOtherApps: true)
                if #available(macOS 14, *) {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                } else {
                    NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
                }
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help("Settings")

            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .buttonStyle(.borderless)
            .keyboardShortcut("q", modifiers: .command)
            .help("Quit ProductiveTimer (⌘Q)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}
