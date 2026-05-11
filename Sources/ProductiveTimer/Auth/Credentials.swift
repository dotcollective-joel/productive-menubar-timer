import Foundation

struct Credentials: Sendable, Equatable {
    var token: String
    var organizationId: String
    var personId: String
    var email: String
}

final class CredentialsStore {
    private let keychain: Keychain
    private let defaults: UserDefaults

    private enum Account {
        static let token = "api-token"
    }
    private enum Key {
        static let organizationId = "organizationId"
        static let personId = "personId"
        static let email = "email"
    }

    init(keychain: Keychain = Keychain(), defaults: UserDefaults = .standard) {
        self.keychain = keychain
        self.defaults = defaults
    }

    func load() -> Credentials? {
        guard let token = keychain.get(Account.token),
              let orgId = defaults.string(forKey: Key.organizationId),
              let personId = defaults.string(forKey: Key.personId),
              let email = defaults.string(forKey: Key.email),
              !token.isEmpty else {
            return nil
        }
        return Credentials(token: token, organizationId: orgId, personId: personId, email: email)
    }

    func save(_ credentials: Credentials) throws {
        try keychain.set(credentials.token, for: Account.token)
        defaults.set(credentials.organizationId, forKey: Key.organizationId)
        defaults.set(credentials.personId, forKey: Key.personId)
        defaults.set(credentials.email, forKey: Key.email)
    }

    func clear() {
        keychain.delete(Account.token)
        defaults.removeObject(forKey: Key.organizationId)
        defaults.removeObject(forKey: Key.personId)
        defaults.removeObject(forKey: Key.email)
    }
}
