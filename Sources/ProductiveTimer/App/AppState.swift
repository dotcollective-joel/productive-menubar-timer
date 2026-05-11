import Foundation
import Observation

@Observable
@MainActor
final class AppState {
    // Credentials
    var credentials: Credentials?

    // Today's data
    var todayEntries: [TimeEntry] = []
    var activeTimers: [TimerRecord] = []
    var loading: Bool = false
    var lastError: String?

    // Polish toggles (persisted in UserDefaults)
    var launchAtLoginEnabled: Bool = false
    var hotkeyEnabled: Bool = true
    var idleThresholdMinutes: Int = 5

    // Window targets — the App scene observes these to drive Window presentation.
    var editingEntry: TimeEntry?
    var newTimerOpen: Bool = false

    /// Bumps once per second. The menu-bar label reads it to drive live elapsed time
    /// without using a TimelineView (which crashes inside MenuBarExtra labels).
    var clockTick: Int = 0
    private var tickerTask: Task<Void, Never>?

    let api: ProductiveApi
    private let client: ApiClient
    private let credentialsStore: CredentialsStore
    private let defaults: UserDefaults

    private enum DefaultsKey {
        static let hotkeyEnabled = "hotkeyEnabled"
        static let launchAtLogin = "launchAtLogin"
        static let idleThresholdMinutes = "idleThresholdMinutes"
    }

    init(client: ApiClient = ApiClient(),
         credentialsStore: CredentialsStore = CredentialsStore(),
         defaults: UserDefaults = .standard) {
        self.client = client
        self.api = ProductiveApi(client: client)
        self.credentialsStore = credentialsStore
        self.defaults = defaults

        if defaults.object(forKey: DefaultsKey.hotkeyEnabled) != nil {
            hotkeyEnabled = defaults.bool(forKey: DefaultsKey.hotkeyEnabled)
        }
        if defaults.object(forKey: DefaultsKey.launchAtLogin) != nil {
            launchAtLoginEnabled = defaults.bool(forKey: DefaultsKey.launchAtLogin)
        }
        if let idle = defaults.object(forKey: DefaultsKey.idleThresholdMinutes) as? Int {
            idleThresholdMinutes = idle
        }
        startTicker()
    }

    private func startTicker() {
        tickerTask?.cancel()
        tickerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self?.clockTick &+= 1
            }
        }
    }

    // MARK: - Lifecycle

    func bootstrap() async {
        if let saved = credentialsStore.load() {
            await applyCredentials(saved)
            await refresh()
        }
    }

    func signIn(token: String, organizationId: String, email: String) async throws {
        let temp = Credentials(token: token, organizationId: organizationId, personId: "", email: email)
        await client.setCredentials(temp)
        guard let person = try await api.findPerson(byEmail: email) else {
            throw ApiError.http(status: 404, body: "No person found with email \(email)")
        }
        let final = Credentials(token: token, organizationId: organizationId, personId: person.id, email: email)
        try credentialsStore.save(final)
        await applyCredentials(final)
        await refresh()
    }

    func signOut() async {
        credentialsStore.clear()
        credentials = nil
        todayEntries = []
        activeTimers = []
        await client.setCredentials(nil)
    }

    private func applyCredentials(_ creds: Credentials) async {
        credentials = creds
        await client.setCredentials(creds)
    }

    // MARK: - Today

    func refresh() async {
        guard let creds = credentials else { return }
        loading = true
        defer { loading = false }
        do {
            let entries = try await api.listTimeEntries(date: Date(), personId: creds.personId)
            self.todayEntries = entries
            self.activeTimers = []
            self.lastError = nil
        } catch {
            self.lastError = (error as? ApiError)?.description ?? "\(error)"
        }
    }

    var runningTimer: TimerRecord? {
        activeTimers.first(where: { $0.isRunning })
    }

    func runningTimerForEntry(_ entryId: String) -> TimerRecord? {
        activeTimers.first(where: { $0.isRunning && $0.timeEntryId == entryId })
    }

    /// True if the entry is currently being tracked. Productive surfaces this via
    /// `timer_started_at`/`timer_stopped_at` on the time entry itself.
    func isEntryRunning(_ entry: TimeEntry) -> Bool {
        if runningTimerForEntry(entry.id) != nil { return true }
        return entry.isTracking
    }

    /// The reference timestamp to use for live elapsed time on this entry, if it's running.
    func runningStartedAt(for entry: TimeEntry) -> Date? {
        if let t = runningTimerForEntry(entry.id)?.startedAt { return t }
        return entry.isTracking ? entry.timerStartedAt : nil
    }

    // MARK: - Mutations

    /// Action invoked by the global hotkey: stop the running timer, or start the most recent entry if none is running.
    func handleHotkeyToggle() async {
        if let running = runningTimer {
            do {
                _ = try await api.stopTimer(id: running.id)
                await refresh()
            } catch {
                self.lastError = "\(error)"
            }
            return
        }
        if let recent = todayEntries.first {
            await toggleTimer(for: recent)
        }
    }

    func toggleTimer(for entry: TimeEntry) async {
        do {
            if isEntryRunning(entry) {
                try await stopTimerForEntry(entry)
            } else {
                if let other = runningTimer {
                    _ = try await api.stopTimer(id: other.id)
                } else if let runningEntry = todayEntries.first(where: { $0.isTracking && $0.id != entry.id }) {
                    try await stopTimerForEntry(runningEntry)
                }
                _ = try await api.startTimer(forEntry: entry.id)
            }
            await refresh()
        } catch {
            self.lastError = "\(error)"
        }
    }

    /// Stop the timer running on this entry. Tries the cached list first, falls back
    /// to fetching `/timers?filter[time_entry_id]` if we don't already know the timer's id.
    private func stopTimerForEntry(_ entry: TimeEntry) async throws {
        if let running = runningTimerForEntry(entry.id) {
            _ = try await api.stopTimer(id: running.id)
            return
        }
        let timers = try await api.listTimers(timeEntryId: entry.id)
        guard let runningTimer = timers.first(where: { $0.stoppedAt == nil }) ?? timers.last else {
            return
        }
        _ = try await api.stopTimer(id: runningTimer.id)
    }

    /// Start a brand-new timer. Returns nil on success or a user-facing error message on failure.
    func startNewTimer(serviceId: String, taskId: String?, note: String?, startingMinutes: Int = 0) async -> String? {
        guard let creds = credentials else { return "Not signed in" }
        do {
            if let runningEntry = todayEntries.first(where: { $0.isTracking }) {
                try await stopTimerForEntry(runningEntry)
            }
            let newEntry = try await api.createTimeEntry(
                serviceId: serviceId,
                taskId: taskId,
                note: note,
                personId: creds.personId,
                startingMinutes: startingMinutes
            )
            _ = try await api.startTimer(forEntry: newEntry.id)
            await refresh()
            return nil
        } catch let error as ApiError {
            return Self.friendlyMessage(for: error)
        } catch {
            return "\(error)"
        }
    }

    private static func friendlyMessage(for error: ApiError) -> String {
        let raw = error.description
        if raw.contains("service_budget_closed") || raw.contains("budget is closed") {
            return "This service's budget is closed in Productive. Pick a different service."
        }
        if raw.contains("invalid_attribute") {
            return "Productive rejected the request. \(raw)"
        }
        return raw
    }

    func updateEntry(id: String, attributes: [String: Any]) async {
        do {
            _ = try await api.updateTimeEntry(id: id, attributes: attributes)
            await refresh()
        } catch {
            self.lastError = "\(error)"
        }
    }

    func deleteEntry(id: String) async {
        do {
            try await api.deleteTimeEntry(id: id)
            await refresh()
        } catch {
            self.lastError = "\(error)"
        }
    }

    // MARK: - Settings persistence

    func setHotkeyEnabled(_ enabled: Bool) {
        hotkeyEnabled = enabled
        defaults.set(enabled, forKey: DefaultsKey.hotkeyEnabled)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginEnabled = enabled
        defaults.set(enabled, forKey: DefaultsKey.launchAtLogin)
    }

    func setIdleThresholdMinutes(_ minutes: Int) {
        idleThresholdMinutes = minutes
        defaults.set(minutes, forKey: DefaultsKey.idleThresholdMinutes)
    }
}
