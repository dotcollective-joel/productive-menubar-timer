import SwiftUI

struct NewTimerView: View {
    @Environment(AppState.self) private var state

    private func dismiss() { state.newTimerOpen = false }

    @State private var model: NewTimerPickerModel?
    @State private var note: String = ""
    @State private var startingMinutesText: String = ""
    @State private var submitting: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("New timer").font(.headline)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            if let model {
                pickers(model: model)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Note").font(.caption).foregroundStyle(.secondary)
                TextField("Optional note", text: $note)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Start with").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    TextField("e.g. 30, 1h 15m, 1:30", text: $startingMinutesText)
                        .textFieldStyle(.roundedBorder)
                    if let parsedMinutes, parsedMinutes > 0 {
                        Text(DurationFormatter.compact(minutes: parsedMinutes))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if !startingMinutesText.isEmpty && parsedMinutes == nil {
                        Text("?")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .help("Couldn't parse. Try \"30\", \"1h 30m\", or \"1:30\".")
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            HStack {
                Spacer()
                Button {
                    Task { await submit() }
                } label: {
                    if submitting {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Start timer")
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(model?.selectedService == nil || submitting)
            }
        }
        .padding(16)
        .task {
            if model == nil {
                let m = NewTimerPickerModel(api: state.api)
                self.model = m
                await m.loadProjects()
            }
        }
    }

    private struct ServiceGroup: Identifiable {
        let id: String              // deal id, or "ungrouped"
        let dealLabel: String?      // section header, nil when ungrouped
        let services: [Service]
    }

    private func servicesByDeal(_ services: [Service]) -> [ServiceGroup] {
        // Bucket by deal id (a deal can collide with another by name).
        var order: [String] = []
        var byDealId: [String: [Service]] = [:]
        var ungrouped: [Service] = []
        for service in services {
            if let dealId = service.dealId {
                if byDealId[dealId] == nil { order.append(dealId) }
                byDealId[dealId, default: []].append(service)
            } else {
                ungrouped.append(service)
            }
        }

        // Count names so we know when to disambiguate.
        var nameCounts: [String: Int] = [:]
        for dealId in order {
            let name = byDealId[dealId]?.first?.dealName ?? ""
            nameCounts[name, default: 0] += 1
        }

        var groups = order.map { dealId -> ServiceGroup in
            let svcs = byDealId[dealId] ?? []
            let sample = svcs.first
            let label = dealSectionLabel(sample: sample, needsDisambiguation: (nameCounts[sample?.dealName ?? ""] ?? 0) > 1)
            return ServiceGroup(id: dealId, dealLabel: label, services: svcs)
        }
        if !ungrouped.isEmpty {
            groups.append(ServiceGroup(id: "ungrouped", dealLabel: nil, services: ungrouped))
        }
        return groups
    }

    private func dealSectionLabel(sample: Service?, needsDisambiguation: Bool) -> String? {
        guard let sample else { return nil }
        let base = sample.dealName ?? "(Unnamed deal)"
        guard needsDisambiguation else { return base }
        var extras: [String] = []
        if let number = sample.dealNumber {
            extras.append("#\(number)")
        }
        if let start = sample.dealStartDate {
            extras.append(yearMonth(start))
        }
        let suffix = extras.joined(separator: " · ")
        return suffix.isEmpty ? base : "\(base) — \(suffix)"
    }

    private func yearMonth(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        f.locale = Locale(identifier: "en_AU")
        return f.string(from: date)
    }

    private func submit() async {
        guard let svc = model?.selectedService?.id else { return }
        submitting = true
        errorMessage = nil
        let result = await state.startNewTimer(
            serviceId: svc,
            taskId: model?.selectedTask?.id,
            note: note.isEmpty ? nil : note,
            startingMinutes: parsedMinutes ?? 0
        )
        submitting = false
        if let result {
            errorMessage = result
        } else {
            dismiss()
        }
    }

    private var parsedMinutes: Int? {
        DurationParser.parseMinutes(startingMinutesText)
    }

    @ViewBuilder
    private func pickers(model: NewTimerPickerModel) -> some View {
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 2) {
            Text("Project").font(.caption).foregroundStyle(.secondary)
            Picker("Project", selection: $model.selectedProject) {
                Text("Select a project").tag(Project?.none)
                ForEach(model.projects) { project in
                    Text(project.name).tag(Project?.some(project))
                }
            }
            .labelsHidden()
            .disabled(model.loadingProjects)
        }

        VStack(alignment: .leading, spacing: 2) {
            Text("Service").font(.caption).foregroundStyle(.secondary)
            Picker("Service", selection: $model.selectedService) {
                Text("Select a service").tag(Service?.none)
                ForEach(servicesByDeal(model.services)) { group in
                    if let label = group.dealLabel {
                        Section(label) {
                            ForEach(group.services) { service in
                                Text(service.name).tag(Service?.some(service))
                            }
                        }
                    } else {
                        ForEach(group.services) { service in
                            Text(service.name).tag(Service?.some(service))
                        }
                    }
                }
            }
            .labelsHidden()
            .disabled(model.services.isEmpty || model.loadingServices)
        }

        VStack(alignment: .leading, spacing: 2) {
            Text("Task (optional)").font(.caption).foregroundStyle(.secondary)
            Picker("Task", selection: $model.selectedTask) {
                Text("None").tag(TaskItem?.none)
                ForEach(model.tasks) { task in
                    Text(task.title).tag(TaskItem?.some(task))
                }
            }
            .labelsHidden()
            .disabled(model.tasks.isEmpty || model.loadingTasks)
        }

        if let err = model.lastError {
            Text(err).font(.caption).foregroundStyle(.red)
        }
    }
}
