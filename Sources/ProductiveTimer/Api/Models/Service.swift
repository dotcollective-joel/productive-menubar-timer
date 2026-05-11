import Foundation

struct Service: JsonApiModel, Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var projectId: String?
    var dealId: String?
    var dealName: String?
    var dealNumber: Int?
    var dealStartDate: Date?
    var dealEndDate: Date?

    init(json: [String: Any], index: ResourceIndex) throws {
        id = try json.requireString("id")
        name = json.attributes().string("name") ?? "(untitled service)"
        projectId = ResourceIndex.relRef(in: json.relationships(), key: "project")?.id

        if let deal = ResourceIndex.relRef(in: json.relationships(), key: "deal") {
            dealId = deal.id
            if let resource = index.resource(type: deal.type, id: deal.id) {
                let attrs = resource.attributes()
                dealName = attrs.string("name")
                dealNumber = attrs.int("number")
                dealStartDate = DateFormats.parseDay(attrs.string("date"))
                dealEndDate = DateFormats.parseDay(attrs.string("end_date"))
            }
        }
    }
}
