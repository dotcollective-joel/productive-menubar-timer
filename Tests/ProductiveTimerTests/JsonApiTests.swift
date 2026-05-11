import Foundation
import Testing
@testable import ProductiveTimer

@Suite("JSON:API decoding")
struct JsonApiTests {
    @Test func decodeTimeEntriesList() throws {
        let data = try fixture("time_entries_list")
        let entries: [TimeEntry] = try JsonApi.decodeList(data)

        try #require(entries.count == 2)

        let first = entries[0]
        #expect(first.id == "1001")
        #expect(first.minutes == 45)
        #expect(first.billableMinutes == 45)
        #expect(first.note == "Fixing the build")
        #expect(first.serviceId == "10")
        #expect(first.serviceName == "Development")
        #expect(first.projectId == "30")
        #expect(first.projectName == "ProductiveTimer")
        #expect(first.taskId == "20")
        #expect(first.taskTitle == "Build login screen")
        #expect(first.isTracking, "first entry has timer_started_at > timer_stopped_at, should be running")

        let second = entries[1]
        #expect(second.id == "1002")
        #expect(second.taskId == nil)
        #expect(second.serviceName == "Internal")
        #expect(second.projectName == "Admin")
        #expect(!second.isTracking, "second entry has timer_started_at null, should not be running")
    }

    @Test func decodeRunningTimer() throws {
        let data = try fixture("timer_running")
        let timer: TimerRecord = try JsonApi.decodeOne(data)

        #expect(timer.id == "9001")
        #expect(timer.isRunning)
        #expect(timer.timeEntryId == "1001")
        #expect(timer.startedAt != nil)
        #expect(timer.stoppedAt == nil)
    }

    private func fixture(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
            throw NSError(domain: "fixture", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "missing \(name).json"])
        }
        return try Data(contentsOf: url)
    }
}
