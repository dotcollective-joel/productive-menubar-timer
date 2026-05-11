import Foundation

protocol JsonApiModel {
    init(json: [String: Any], index: ResourceIndex) throws
}

struct ResourceIndex {
    private let lookup: [String: [String: Any]]

    init(included: [[String: Any]]) {
        var lookup: [String: [String: Any]] = [:]
        for resource in included {
            guard let id = resource["id"] as? String,
                  let type = resource["type"] as? String else { continue }
            lookup["\(type):\(id)"] = resource
        }
        self.lookup = lookup
    }

    static let empty = ResourceIndex(included: [])

    func resource(type: String, id: String) -> [String: Any]? {
        lookup["\(type):\(id)"]
    }
}

enum JsonApiError: Error {
    case missingField(String)
    case malformed(String)
}

enum JsonApi {
    /// Decode a JSON:API list document into typed models.
    static func decodeList<M: JsonApiModel>(_ data: Data) throws -> [M] {
        let env = try envelope(from: data)
        let primary = (env["data"] as? [[String: Any]]) ?? []
        let index = ResourceIndex(included: env["included"] as? [[String: Any]] ?? [])
        return try primary.map { try M(json: $0, index: index) }
    }

    /// Decode a JSON:API single-resource document.
    static func decodeOne<M: JsonApiModel>(_ data: Data) throws -> M {
        let env = try envelope(from: data)
        guard let primary = env["data"] as? [String: Any] else {
            throw JsonApiError.malformed("data must be an object")
        }
        let index = ResourceIndex(included: env["included"] as? [[String: Any]] ?? [])
        return try M(json: primary, index: index)
    }

    private static func envelope(from data: Data) throws -> [String: Any] {
        guard let env = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw JsonApiError.malformed("response is not an object")
        }
        return env
    }
}

extension Dictionary where Key == String, Value == Any {
    func attributes() -> [String: Any] { (self["attributes"] as? [String: Any]) ?? [:] }
    func relationships() -> [String: Any] { (self["relationships"] as? [String: Any]) ?? [:] }

    func requireString(_ key: String) throws -> String {
        guard let v = self[key] as? String else { throw JsonApiError.missingField(key) }
        return v
    }

    func string(_ key: String) -> String? { self[key] as? String }
    func int(_ key: String) -> Int? {
        if let i = self[key] as? Int { return i }
        if let n = self[key] as? NSNumber { return n.intValue }
        return nil
    }
    func bool(_ key: String) -> Bool? { self[key] as? Bool }
}

extension ResourceIndex {
    /// Resolve a to-one relationship ref → returns (type, id) if present.
    static func relRef(in relationships: [String: Any], key: String) -> (type: String, id: String)? {
        guard let rel = relationships[key] as? [String: Any],
              let data = rel["data"] as? [String: Any],
              let type = data["type"] as? String,
              let id = data["id"] as? String else { return nil }
        return (type, id)
    }
}

enum DateFormats {
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let iso8601NoFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static let calendarDay: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func parseTimestamp(_ string: String?) -> Date? {
        guard let s = string else { return nil }
        return iso8601.date(from: s) ?? iso8601NoFraction.date(from: s)
    }

    static func parseDay(_ string: String?) -> Date? {
        guard let s = string else { return nil }
        return calendarDay.date(from: s)
    }

    static func formatDay(_ date: Date) -> String {
        calendarDay.string(from: date)
    }
}
