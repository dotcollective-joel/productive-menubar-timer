import Foundation

struct Project: JsonApiModel, Identifiable, Hashable, Sendable {
    let id: String
    var name: String

    init(json: [String: Any], index: ResourceIndex) throws {
        id = try json.requireString("id")
        name = json.attributes().string("name") ?? "(untitled project)"
    }
}
