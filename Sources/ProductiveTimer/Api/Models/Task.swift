import Foundation

/// `Task` is a Swift keyword in this context, so we name the model `TaskItem`.
struct TaskItem: JsonApiModel, Identifiable, Hashable, Sendable {
    let id: String
    var title: String
    var projectId: String?

    init(json: [String: Any], index: ResourceIndex) throws {
        id = try json.requireString("id")
        title = json.attributes().string("title") ?? "(untitled task)"
        projectId = ResourceIndex.relRef(in: json.relationships(), key: "project")?.id
    }
}
