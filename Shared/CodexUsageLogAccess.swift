import Foundation

enum CodexUsageLogAccess {
    private static let bookmarkKey = "CodexUsageWidget.CodexLogBookmark"
    private static let pathKey = "CodexUsageWidget.CodexLogPath"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: CodexUsageStore.appGroupID)
    }

    static func saveBookmark(for url: URL) throws {
        let data = try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
        defaults?.set(data, forKey: bookmarkKey)
        defaults?.set(url.path, forKey: pathKey)
    }

    static func resolveBookmark() throws -> URL? {
        guard let data = defaults?.data(forKey: bookmarkKey) else { return nil }
        var isStale = false
        let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &isStale)
        if isStale {
            try saveBookmark(for: url)
        }
        return url
    }

    static func storedPath() -> String? {
        defaults?.string(forKey: pathKey)
    }
}
