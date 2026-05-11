import Foundation

struct TimeEntry: JsonApiModel, Identifiable, Equatable, Sendable {
    let id: String
    var date: Date
    var minutes: Int
    var billableMinutes: Int
    var note: String?
    /// Productive surfaces timer state directly on the time entry via two attributes.
    /// A timer is "currently running" when `timerStartedAt` exists and is more recent than `timerStoppedAt`.
    var timerStartedAt: Date?
    var timerStoppedAt: Date?

    var serviceId: String?
    var serviceName: String?
    var projectId: String?
    var projectName: String?
    var taskId: String?
    var taskTitle: String?

    var isTracking: Bool {
        guard let started = timerStartedAt else { return false }
        if let stopped = timerStoppedAt {
            return started >= stopped
        }
        return true
    }

    /// Display-friendly note with HTML markup stripped (memoised; HTML strip is computed once at decode time).
    var displayNote: String? { _displayNote }
    private var _displayNote: String?

    private static func stripHTML(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let stripped = raw
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return stripped.isEmpty ? nil : stripped
    }

    init(json: [String: Any], index: ResourceIndex) throws {
        id = try json.requireString("id")
        let attrs = json.attributes()
        let rels = json.relationships()

        date = DateFormats.parseDay(attrs.string("date")) ?? Date()
        minutes = attrs.int("time") ?? 0
        billableMinutes = attrs.int("billable_time") ?? 0
        note = attrs.string("note")
        _displayNote = Self.stripHTML(attrs.string("note"))
        timerStartedAt = DateFormats.parseTimestamp(attrs.string("timer_started_at"))
        timerStoppedAt = DateFormats.parseTimestamp(attrs.string("timer_stopped_at"))

        if let svc = ResourceIndex.relRef(in: rels, key: "service") {
            serviceId = svc.id
            if let resource = index.resource(type: svc.type, id: svc.id) {
                serviceName = resource.attributes().string("name")
                if let proj = ResourceIndex.relRef(in: resource.relationships(), key: "project"),
                   let projResource = index.resource(type: proj.type, id: proj.id) {
                    projectId = proj.id
                    projectName = projResource.attributes().string("name")
                }
            }
        }

        if let task = ResourceIndex.relRef(in: rels, key: "task") {
            taskId = task.id
            if let resource = index.resource(type: task.type, id: task.id) {
                taskTitle = resource.attributes().string("title")
            }
        }
    }
}
