import SwiftUI

struct EditEntryView: View {
    @Environment(AppState.self) private var state

    private func dismiss() { state.editingEntry = nil }

    let entry: TimeEntry

    @State private var note: String
    @State private var minutes: Int
    @State private var saving: Bool = false
    @State private var errorMessage: String?

    init(entry: TimeEntry) {
        self.entry = entry
        _note = State(initialValue: entry.displayNote ?? "")
        _minutes = State(initialValue: entry.minutes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Edit entry").font(.headline)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let project = entry.projectName {
                    Text(project).font(.caption).foregroundStyle(.secondary)
                }
                if let service = entry.serviceName {
                    Text(service).font(.subheadline)
                }
                if let task = entry.taskTitle {
                    Text(task).font(.caption).foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Note").font(.caption).foregroundStyle(.secondary)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $note)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Color(nsColor: .textBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .frame(height: 90)

                    if note.isEmpty {
                        Text("Note")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 14)
                            .allowsHitTesting(false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Duration (minutes)").font(.caption).foregroundStyle(.secondary)
                Stepper("\(minutes) min", value: $minutes, in: 0...(24 * 60), step: 5)
            }

            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(.red)
            }

            Spacer()

            HStack {
                Button("Delete", role: .destructive) {
                    Task {
                        await state.deleteEntry(id: entry.id)
                        dismiss()
                    }
                }
                Spacer()
                Button {
                    Task { await save() }
                } label: {
                    if saving { ProgressView().controlSize(.small) } else { Text("Save") }
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(saving)
            }
        }
        .padding(16)
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let attributes: [String: Any] = [
            "note": note.asProductiveBulletList(),
            "time": minutes
        ]
        await state.updateEntry(id: entry.id, attributes: attributes)
        dismiss()
    }
}
