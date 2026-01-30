import Foundation

struct CodexUsageSnapshot: Codable, Equatable {
    let date: String
    let inputTokens: Int
    let outputTokens: Int
    let cacheCreationTokens: Int
    let cacheReadTokens: Int
    let totalTokens: Int
    let totalCost: Double
    let modelsUsed: [String]
}

struct CodexUsagePayload: Codable, Equatable {
    let snapshot: CodexUsageSnapshot?
    let weekSnapshot: CodexUsageSnapshot?
    let updatedAt: Date
    let errorMessage: String?
    let warnings: [String]?
    let rawOutput: String?
}
