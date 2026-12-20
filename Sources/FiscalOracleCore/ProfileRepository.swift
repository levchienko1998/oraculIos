import Foundation

public struct ProfileRepository {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "fiscal_oracle_profile_v1") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> OracleProfile {
        guard let data = defaults.data(forKey: key),
              var profile = try? JSONDecoder().decode(OracleProfile.self, from: data)
        else { return OracleProfile() }
        profile.reconcileAnomalyCollection()
        return profile
    }

    public func save(_ profile: OracleProfile) {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        defaults.set(data, forKey: key)
    }

    public func remove() {
        defaults.removeObject(forKey: key)
    }
}
