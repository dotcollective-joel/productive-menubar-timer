import Foundation

struct Person: JsonApiModel, Identifiable, Equatable, Sendable {
    let id: String
    var firstName: String?
    var lastName: String?
    var email: String?

    var displayName: String {
        [firstName, lastName].compactMap { $0 }.joined(separator: " ")
    }

    init(json: [String: Any], index: ResourceIndex) throws {
        id = try json.requireString("id")
        let attrs = json.attributes()
        firstName = attrs.string("first_name")
        lastName = attrs.string("last_name")
        email = attrs.string("email")
    }
}
