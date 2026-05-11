import Foundation
import Observation

@Observable
@MainActor
final class NewTimerPickerModel {
    var projects: [Project] = []
    var services: [Service] = []
    var tasks: [TaskItem] = []

    var selectedProject: Project? {
        didSet { Task { await onProjectChanged() } }
    }
    var selectedService: Service?
    var selectedTask: TaskItem?

    var loadingProjects: Bool = false
    var loadingServices: Bool = false
    var loadingTasks: Bool = false
    var lastError: String?

    private let api: ProductiveApi

    init(api: ProductiveApi) {
        self.api = api
    }

    func loadProjects() async {
        guard projects.isEmpty else { return }
        loadingProjects = true
        defer { loadingProjects = false }
        do {
            projects = try await api.listProjects()
        } catch {
            lastError = "\(error)"
        }
    }

    private func onProjectChanged() async {
        services = []
        tasks = []
        selectedService = nil
        selectedTask = nil
        guard let id = selectedProject?.id else { return }

        loadingServices = true
        loadingTasks = true
        defer {
            loadingServices = false
            loadingTasks = false
        }

        do {
            async let svcs = api.listServices(projectId: id)
            async let tsk = api.listTasks(projectId: id)
            services = try await svcs
            tasks = try await tsk
        } catch {
            lastError = "\(error)"
        }
    }
}
