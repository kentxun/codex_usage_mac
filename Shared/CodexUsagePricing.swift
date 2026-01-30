import Foundation

struct CodexUsageRate: Equatable {
    let inputPerMillion: Double
    let cachedInputPerMillion: Double
    let outputPerMillion: Double
}

enum CodexUsagePricing {
    // OpenAI pricing (per 1M tokens). Update if your plan or pricing changes.
    private static let rates: [String: CodexUsageRate] = [
        "gpt-5.2": CodexUsageRate(inputPerMillion: 1.75, cachedInputPerMillion: 0.175, outputPerMillion: 14.00),
        "gpt-5.1": CodexUsageRate(inputPerMillion: 1.25, cachedInputPerMillion: 0.125, outputPerMillion: 10.00),
        "gpt-5": CodexUsageRate(inputPerMillion: 1.25, cachedInputPerMillion: 0.125, outputPerMillion: 10.00),
        "gpt-5-mini": CodexUsageRate(inputPerMillion: 0.25, cachedInputPerMillion: 0.025, outputPerMillion: 2.00),
        "gpt-5-nano": CodexUsageRate(inputPerMillion: 0.05, cachedInputPerMillion: 0.005, outputPerMillion: 0.40),
        "gpt-5.2-codex": CodexUsageRate(inputPerMillion: 1.75, cachedInputPerMillion: 0.175, outputPerMillion: 14.00),
        "gpt-5.1-codex-max": CodexUsageRate(inputPerMillion: 1.25, cachedInputPerMillion: 0.125, outputPerMillion: 10.00),
        "gpt-5.1-codex": CodexUsageRate(inputPerMillion: 1.25, cachedInputPerMillion: 0.125, outputPerMillion: 10.00),
        "gpt-5-codex": CodexUsageRate(inputPerMillion: 1.25, cachedInputPerMillion: 0.125, outputPerMillion: 10.00),
        "gpt-5.1-codex-mini": CodexUsageRate(inputPerMillion: 0.25, cachedInputPerMillion: 0.025, outputPerMillion: 2.00),
        "codex-mini-latest": CodexUsageRate(inputPerMillion: 1.50, cachedInputPerMillion: 0.375, outputPerMillion: 6.00),
        "gpt-4.1": CodexUsageRate(inputPerMillion: 2.00, cachedInputPerMillion: 0.50, outputPerMillion: 8.00),
        "gpt-4.1-mini": CodexUsageRate(inputPerMillion: 0.40, cachedInputPerMillion: 0.10, outputPerMillion: 1.60),
        "gpt-4.1-nano": CodexUsageRate(inputPerMillion: 0.10, cachedInputPerMillion: 0.025, outputPerMillion: 0.40),
        "gpt-4o": CodexUsageRate(inputPerMillion: 2.50, cachedInputPerMillion: 1.25, outputPerMillion: 10.00),
        "gpt-4o-mini": CodexUsageRate(inputPerMillion: 0.15, cachedInputPerMillion: 0.075, outputPerMillion: 0.60)
    ]

    private static let aliases: [String: String] = [:]

    static func cost(for model: String,
                     inputTokens: Int,
                     cachedInputTokens: Int,
                     outputTokens: Int) -> Double? {
        let normalized = normalizeModel(model)
        let resolvedModel = aliases[normalized] ?? normalized
        guard let rate = rates[resolvedModel] else { return nil }

        let cached = max(0, min(inputTokens, cachedInputTokens))
        let billableInput = max(0, inputTokens - cached)
        let output = max(0, outputTokens)

        return (Double(billableInput) / 1_000_000.0) * rate.inputPerMillion
            + (Double(cached) / 1_000_000.0) * rate.cachedInputPerMillion
            + (Double(output) / 1_000_000.0) * rate.outputPerMillion
    }

    private static func normalizeModel(_ model: String) -> String {
        let trimmed = model.split(separator: "/").last.map(String.init) ?? model
        var base = trimmed
        if let range = base.range(of: "-\\d{4}-\\d{2}-\\d{2}$", options: .regularExpression) {
            base.removeSubrange(range)
        }
        return base
    }
}
