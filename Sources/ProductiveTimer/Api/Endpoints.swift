import Foundation

/// High-level wrapper on top of `ApiClient` that maps Productive's resources to typed models.
struct ProductiveApi {
    let client: ApiClient

    init(client: ApiClient) { self.client = client }

    // MARK: - People

    func findPerson(byEmail email: String) async throws -> Person? {
        let endpoint = Endpoint(
            method: "GET",
            path: "people",
            query: [("filter[email]", email), ("page[size]", "1")]
        )
        let data = try await client.send(endpoint)
        let people: [Person] = try JsonApi.decodeList(data)
        return people.first
    }

    // MARK: - Time entries

    func listTimeEntries(date: Date, personId: String) async throws -> [TimeEntry] {
        let endpoint = Endpoint(
            method: "GET",
            path: "time_entries",
            query: [
                ("filter[date]", DateFormats.formatDay(date)),
                ("filter[person_id]", personId),
                ("include", "service,service.project,task"),
                ("page[size]", "200")
            ]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeList(data)
    }

    func createTimeEntry(serviceId: String, taskId: String?, note: String?, personId: String, startingMinutes: Int = 0, date: Date = Date()) async throws -> TimeEntry {
        var attributes: [String: Any] = [
            "date": DateFormats.formatDay(date),
            "time": max(0, startingMinutes),
            "track_method_id": 4
        ]
        if let note, !note.isEmpty {
            attributes["note"] = note.asProductiveBulletList()
        }

        var relationships: [String: Any] = [
            "service": ["data": ["type": "services", "id": serviceId]],
            "person": ["data": ["type": "people", "id": personId]]
        ]
        if let taskId {
            relationships["task"] = ["data": ["type": "tasks", "id": taskId]]
        }

        let endpoint = Endpoint(
            method: "POST",
            path: "time_entries",
            body: [
                "data": [
                    "type": "time_entries",
                    "attributes": attributes,
                    "relationships": relationships
                ]
            ]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeOne(data)
    }

    func updateTimeEntry(id: String, attributes: [String: Any]) async throws -> TimeEntry {
        let endpoint = Endpoint(
            method: "PATCH",
            path: "time_entries/\(id)",
            body: [
                "data": [
                    "type": "time_entries",
                    "id": id,
                    "attributes": attributes
                ]
            ]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeOne(data)
    }

    func deleteTimeEntry(id: String) async throws {
        let endpoint = Endpoint(method: "DELETE", path: "time_entries/\(id)")
        _ = try await client.send(endpoint)
    }

    // MARK: - Timers

    func listTimers(personId: String) async throws -> [TimerRecord] {
        let endpoint = Endpoint(
            method: "GET",
            path: "timers",
            query: [
                ("filter[person_id]", personId),
                ("page[size]", "200")
            ]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeList(data)
    }

    func listTimers(timeEntryId: String) async throws -> [TimerRecord] {
        let endpoint = Endpoint(
            method: "GET",
            path: "timers",
            query: [("filter[time_entry_id]", timeEntryId)]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeList(data)
    }

    func getTimeEntry(id: String) async throws -> TimeEntry {
        let endpoint = Endpoint(
            method: "GET",
            path: "time_entries/\(id)",
            query: [("include", "service,service.project,task")]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeOne(data)
    }

    func startTimer(forEntry timeEntryId: String) async throws -> TimerRecord {
        var attributes: [String: Any] = [:]
        if let id = Int(timeEntryId) { attributes["time_entry_id"] = id }

        let endpoint = Endpoint(
            method: "POST",
            path: "timers",
            body: [
                "data": [
                    "type": "timers",
                    "attributes": attributes
                ]
            ]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeOne(data)
    }

    func startTimer(serviceId: String, taskId: String?, note: String?) async throws -> TimerRecord {
        var attributes: [String: Any] = [:]
        if let id = Int(serviceId) { attributes["service_id"] = id }
        if let taskId, let id = Int(taskId) { attributes["task_id"] = id }
        if let note, !note.isEmpty { attributes["note"] = note.asProductiveBulletList() }

        let endpoint = Endpoint(
            method: "POST",
            path: "timers",
            body: [
                "data": [
                    "type": "timers",
                    "attributes": attributes
                ]
            ]
        )
        let data = try await client.send(endpoint)
        return try JsonApi.decodeOne(data)
    }

    func stopTimer(id: String) async throws -> TimerRecord {
        let endpoint = Endpoint(method: "PATCH", path: "timers/\(id)/stop")
        let data = try await client.send(endpoint)
        return try JsonApi.decodeOne(data)
    }

    // MARK: - Pickers

    func listProjects() async throws -> [Project] {
        try await paginated(
            path: "projects",
            baseQuery: [("filter[status]", "1"), ("sort", "name")]
        )
    }

    func listServices(projectId: String) async throws -> [Service] {
        try await paginated(
            path: "services",
            baseQuery: [
                ("filter[project_id]", projectId),
                ("filter[budget_status][eq]", "1"),          // 1 = Open, 2 = Closed
                ("filter[time_tracking_enabled]", "true"),
                ("include", "deal"),
                ("sort", "name")
            ]
        )
    }

    func listTasks(projectId: String) async throws -> [TaskItem] {
        try await paginated(
            path: "tasks",
            baseQuery: [
                ("filter[project_id]", projectId),
                ("filter[status]", "1,2"),
                ("sort", "title")
            ]
        )
    }

    /// Walks all pages of a JSON:API list endpoint. Stops when a partial page comes back.
    private func paginated<M: JsonApiModel>(path: String, baseQuery: [(String, String)]) async throws -> [M] {
        var all: [M] = []
        var page = 1
        let pageSize = 200
        let maxPages = 50 // hard safety cap
        while page <= maxPages {
            let query = baseQuery + [
                ("page[size]", "\(pageSize)"),
                ("page[number]", "\(page)")
            ]
            let endpoint = Endpoint(method: "GET", path: path, query: query)
            let data = try await client.send(endpoint)
            let batch: [M] = try JsonApi.decodeList(data)
            all.append(contentsOf: batch)
            if batch.count < pageSize { break }
            page += 1
        }
        return all
    }
}
