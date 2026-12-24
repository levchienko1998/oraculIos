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
        if profile.settings.reduceMotion {
            profile.settings.printSpeed = .instant
            profile.settings.reduceMotion = false
            save(profile)
        }
        profile.reconcileAnomalyCollection()
        return profile
    }

    public func save(_ profile: OracleProfile) {
        try? saveChecked(profile)
    }

    public func saveChecked(_ profile: OracleProfile) throws {
        defaults.set(try JSONEncoder().encode(profile), forKey: key)
    }

    public func remove() {
        defaults.removeObject(forKey: key)
    }
}
