import Foundation

/// A running (or recently stopped) timer attached to a time entry.
struct TimerRecord: JsonApiModel, Identifiable, Equatable, Sendable {
    let id: String
    let startedAt: Date?
    let stoppedAt: Date?
    let timeEntryId: String?

    var isRunning: Bool { stoppedAt == nil && startedAt != nil }

    /// Seconds since the timer started, or nil if not running.
    func elapsedSeconds(now: Date = Date()) -> TimeInterval? {
        guard isRunning, let startedAt else { return nil }
        return now.timeIntervalSince(startedAt)
    }

    init(json: [String: Any], index: ResourceIndex) throws {
        id = try json.requireString("id")
        let attrs = json.attributes()
        let rels = json.relationships()
        startedAt = DateFormats.parseTimestamp(attrs.string("started_at"))
        stoppedAt = DateFormats.parseTimestamp(attrs.string("stopped_at"))

        if let ref = ResourceIndex.relRef(in: rels, key: "time_entry") {
            timeEntryId = ref.id
        } else if let id = attrs.int("time_entry_id") {
            timeEntryId = String(id)
        } else if let id = attrs.string("time_entry_id") {
            timeEntryId = id
        } else {
            timeEntryId = nil
        }
    }
}
