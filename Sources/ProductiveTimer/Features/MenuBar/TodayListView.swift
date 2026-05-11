import SwiftUI

struct TodayListView: View {
    @Environment(AppState.self) private var state
    let onEdit: (TimeEntry) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(state.todayEntries) { entry in
                    EntryRow(entry: entry, onEdit: onEdit)
                    Divider().padding(.leading, 14)
                }
            }
        }
    }
}

private struct EntryRow: View {
    @Environment(AppState.self) private var state
    let entry: TimeEntry
    let onEdit: (TimeEntry) -> Void

    @State private var pendingAction = false

    var body: some View {
        let isRunning = state.isEntryRunning(entry)
        let startedAt = state.runningStartedAt(for: entry)

        HStack(spacing: 10) {
            Button {
                pendingAction = true
                Task {
                    await state.toggleTimer(for: entry)
                    pendingAction = false
                }
            } label: {
                Image(systemName: isRunning ? "stop.circle.fill" : "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(isRunning ? .red : .accentColor)
            }
            .buttonStyle(.borderless)
            .disabled(pendingAction)

            VStack(alignment: .leading, spacing: 1) {
                Text(primaryLine).font(.callout).lineLimit(1)
                if let secondary = secondaryLine {
                    Text(secondary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            RunningTimerBadge(entry: entry, runningStartedAt: startedAt)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Edit") { onEdit(entry) }
            Button("Delete", role: .destructive) {
                Task { await state.deleteEntry(id: entry.id) }
            }
            .disabled(isRunning)
        }
    }

    private var primaryLine: String {
        if let note = entry.displayNote { return note }
        if let task = entry.taskTitle { return task }
        return entry.serviceName ?? "Untitled"
    }

    private var secondaryLine: String? {
        var parts: [String] = []
        if let project = entry.projectName { parts.append(project) }
        if let service = entry.serviceName, service != primaryLine { parts.append(service) }
        if let task = entry.taskTitle, task != primaryLine { parts.append(task) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
