import Foundation

enum CodexUsageStore {
    static let appGroupID = "group.com.dongshan.xd.codexusage"
    private static let payloadKey = "CodexUsageWidget.Payload"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static func load() -> CodexUsagePayload? {
        guard let data = defaults?.data(forKey: payloadKey) else { return nil }
        return try? JSONDecoder().decode(CodexUsagePayload.self, from: data)
    }

    static func save(_ payload: CodexUsagePayload) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        defaults?.set(data, forKey: payloadKey)
    }
}
