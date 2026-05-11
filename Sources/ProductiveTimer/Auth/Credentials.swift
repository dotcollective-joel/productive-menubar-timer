import Foundation

struct Credentials: Sendable, Equatable {
    var token: String
    var organizationId: String
    var personId: String
    var email: String
}

final class CredentialsStore {
    private let keychain: Keychain  // kept only to migrate older installs off Keychain
    private let defaults: UserDefaults
    private let fileURL: URL

    private enum Account {
        static let token = "api-token"  // legacy keychain account name
    }
    private enum Key {
        static let organizationId = "organizationId"
        static let personId = "personId"
        static let email = "email"
    }

    init(keychain: Keychain = Keychain(), defaults: UserDefaults = .standard) {
        self.keychain = keychain
        self.defaults = defaults

        let appSupport = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!
        let dir = appSupport.appendingPathComponent("ProductiveTimer", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("credentials.json")
    }

    func load() -> Credentials? {
        let token = loadToken()
        guard let token,
              let orgId = defaults.string(forKey: Key.organizationId),
              let personId = defaults.string(forKey: Key.personId),
              let email = defaults.string(forKey: Key.email),
              !token.isEmpty else {
            return nil
        }
        return Credentials(token: token, organizationId: orgId, personId: personId, email: email)
    }

    func save(_ credentials: Credentials) throws {
        try saveTokenToFile(credentials.token)
        defaults.set(credentials.organizationId, forKey: Key.organizationId)
        defaults.set(credentials.personId, forKey: Key.personId)
        defaults.set(credentials.email, forKey: Key.email)
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
        keychain.delete(Account.token)
        defaults.removeObject(forKey: Key.organizationId)
        defaults.removeObject(forKey: Key.personId)
        defaults.removeObject(forKey: Key.email)
    }

    /// Try the on-disk file first. If empty, migrate from Keychain one final time
    /// (one prompt) so existing installs don't have to re-onboard.
    private func loadToken() -> String? {
        if let fromFile = loadTokenFromFile() { return fromFile }
        if let legacy = keychain.get(Account.token), !legacy.isEmpty {
            try? saveTokenToFile(legacy)
            keychain.delete(Account.token)
            return legacy
        }
        return nil
    }

    private func loadTokenFromFile() -> String? {
        guard let data = try? Data(contentsOf: fileURL),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let token = dict["token"], !token.isEmpty else {
            return nil
        }
        return token
    }

    private func saveTokenToFile(_ token: String) throws {
        let dict = ["token": token]
        let data = try JSONSerialization.data(withJSONObject: dict, options: [])
        try data.write(to: fileURL, options: [.atomic])
        try FileManager.default.setAttributes(
            [.posixPermissions: NSNumber(value: 0o600)],
            ofItemAtPath: fileURL.path
        )
    }
}
