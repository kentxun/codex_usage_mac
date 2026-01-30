import Foundation

struct CodexUsageDailyAggregate: Equatable {
    let date: String
    var inputTokens: Int
    var outputTokens: Int
    var cacheReadTokens: Int
    var cacheCreationTokens: Int
    var totalCost: Double
    var modelsUsed: Set<String>
}

struct CodexUsageLogSummary: Equatable {
    let daily: [CodexUsageDailyAggregate]
    let unknownModels: Set<String>
    let tokenEventCount: Int
}

enum CodexUsageLogReader {
    static func loadDailySummary(from root: URL) throws -> CodexUsageLogSummary {
        let logRoot = resolveLogRoot(from: root)
        let fileURLs = try collectLogFiles(from: logRoot)
        if fileURLs.isEmpty {
            return CodexUsageLogSummary(daily: [], unknownModels: [], tokenEventCount: 0)
        }

        var aggregates: [String: CodexUsageDailyAggregate] = [:]
        var unknownModels: Set<String> = []
        var tokenEventCount = 0

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoFormatterFallback = ISO8601DateFormatter()
        isoFormatterFallback.formatOptions = [.withInternetDateTime]

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = TimeZone.current
        dayFormatter.dateFormat = "yyyy-MM-dd"

        for url in fileURLs {
            try parseFile(at: url,
                          isoFormatter: isoFormatter,
                          isoFormatterFallback: isoFormatterFallback,
                          dayFormatter: dayFormatter,
                          aggregates: &aggregates,
                          unknownModels: &unknownModels,
                          tokenEventCount: &tokenEventCount)
        }

        let daily = aggregates.values.sorted { $0.date < $1.date }
        return CodexUsageLogSummary(daily: daily, unknownModels: unknownModels, tokenEventCount: tokenEventCount)
    }

    private static func resolveLogRoot(from root: URL) -> URL {
        let sessionsURL = root.appendingPathComponent("sessions", isDirectory: true)
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: sessionsURL.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return sessionsURL
        }
        return root
    }

    private static func collectLogFiles(from root: URL) throws -> [URL] {
        let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(resourceKeys)) else {
            return []
        }

        var files: [URL] = []
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: resourceKeys)
            guard values?.isRegularFile == true else { continue }
            if fileURL.pathExtension.lowercased() == "jsonl" {
                files.append(fileURL)
            }
        }

        return files.sorted { $0.path < $1.path }
    }

    private static func parseFile(at url: URL,
                                  isoFormatter: ISO8601DateFormatter,
                                  isoFormatterFallback: ISO8601DateFormatter,
                                  dayFormatter: DateFormatter,
                                  aggregates: inout [String: CodexUsageDailyAggregate],
                                  unknownModels: inout Set<String>,
                                  tokenEventCount: inout Int) throws {
        let data = try Data(contentsOf: url)
        let content = String(decoding: data, as: UTF8.self)

        var previousTotals: RawUsage?
        var currentModel: String?

        for line in content.split(whereSeparator: \.isNewline) {
            guard let entry = parseEvent(from: line) else { continue }
            guard let entryType = entry[LogKeys.type] as? String else { continue }

            if entryType == LogKeys.turnContext {
                if let payload = entry[LogKeys.payload] as? [String: Any],
                   let model = extractModel(from: payload) {
                    currentModel = model
                }
                continue
            }

            guard entryType == LogKeys.eventMsg else { continue }
            guard let payload = entry[LogKeys.payload] as? [String: Any] else { continue }
            guard let payloadType = payload[LogKeys.type] as? String, payloadType == LogKeys.tokenCount else { continue }

            tokenEventCount += 1

            guard let timestamp = entry[LogKeys.timestamp] as? String else { continue }
            let date = isoFormatter.date(from: timestamp) ?? isoFormatterFallback.date(from: timestamp)
            guard let resolvedDate = date else { continue }

            let info = payload[LogKeys.info] as? [String: Any]
            let priorTotals = previousTotals
            let lastUsage = normalizeRawUsage(info?[LogKeys.lastTokenUsage])
            let totalUsage = normalizeRawUsage(info?[LogKeys.totalTokenUsage])
            if let totalUsage {
                previousTotals = totalUsage
            }

            var raw = lastUsage
            if raw == nil, let totalUsage {
                raw = subtractRawUsage(current: totalUsage, previous: priorTotals)
            }
            guard let raw else { continue }

            let delta = convertToDelta(raw)
            if delta.inputTokens == 0
                && delta.cachedInputTokens == 0
                && delta.outputTokens == 0
                && delta.reasoningOutputTokens == 0 {
                continue
            }

            let extractedModel = extractModel(from: payload, info: info)
            if let extractedModel {
                currentModel = extractedModel
            }
            let model = extractedModel ?? currentModel ?? LogKeys.defaultModel

            let day = dayFormatter.string(from: resolvedDate)
            var aggregate = aggregates[day] ?? CodexUsageDailyAggregate(
                date: day,
                inputTokens: 0,
                outputTokens: 0,
                cacheReadTokens: 0,
                cacheCreationTokens: 0,
                totalCost: 0,
                modelsUsed: []
            )

            aggregate.inputTokens += delta.inputTokens
            aggregate.outputTokens += delta.outputTokens
            aggregate.cacheReadTokens += delta.cachedInputTokens

            aggregate.modelsUsed.insert(model)
            if let cost = CodexUsagePricing.cost(
                for: model,
                inputTokens: delta.inputTokens,
                cachedInputTokens: delta.cachedInputTokens,
                outputTokens: delta.outputTokens
            ) {
                aggregate.totalCost += cost
            } else {
                unknownModels.insert(model)
            }

            aggregates[day] = aggregate
        }
    }

    private static func parseEvent(from line: Substring) -> [String: Any]? {
        guard let data = String(line).data(using: .utf8) else { return nil }
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: []) else { return nil }
        return obj as? [String: Any]
    }

    private static func extractModel(from payload: [String: Any], info: [String: Any]? = nil) -> String? {
        if let info {
            if let model = nonEmptyString(info[LogKeys.model]) ?? nonEmptyString(info[LogKeys.modelName]) {
                return model
            }
            if let metadata = info[LogKeys.metadata] as? [String: Any],
               let model = nonEmptyString(metadata[LogKeys.model]) {
                return model
            }
        }

        if let model = nonEmptyString(payload[LogKeys.model]) {
            return model
        }

        if let metadata = payload[LogKeys.metadata] as? [String: Any],
           let model = nonEmptyString(metadata[LogKeys.model]) {
            return model
        }

        return nil
    }
}

private enum LogKeys {
    static let type = "type"
    static let payload = "payload"
    static let timestamp = "timestamp"
    static let turnContext = "turn_context"
    static let eventMsg = "event_msg"
    static let tokenCount = "token_count"
    static let info = "info"
    static let lastTokenUsage = "last_token_usage"
    static let totalTokenUsage = "total_token_usage"
    static let model = "model"
    static let modelName = "model_name"
    static let metadata = "metadata"
    static let inputTokens = "input_tokens"
    static let cachedInputTokens = "cached_input_tokens"
    static let cacheReadInputTokens = "cache_read_input_tokens"
    static let outputTokens = "output_tokens"
    static let reasoningOutputTokens = "reasoning_output_tokens"
    static let totalTokens = "total_tokens"
    static let defaultModel = "gpt-5"
}

private struct RawUsage {
    let inputTokens: Int
    let cachedInputTokens: Int
    let outputTokens: Int
    let reasoningOutputTokens: Int
    let totalTokens: Int
}

private struct DeltaUsage {
    let inputTokens: Int
    let cachedInputTokens: Int
    let outputTokens: Int
    let reasoningOutputTokens: Int
    let totalTokens: Int
}

private func normalizeRawUsage(_ value: Any?) -> RawUsage? {
    guard let record = value as? [String: Any] else { return nil }
    let input = ensureNumber(record[LogKeys.inputTokens])
    let cached = ensureNumber(record[LogKeys.cachedInputTokens] ?? record[LogKeys.cacheReadInputTokens])
    let output = ensureNumber(record[LogKeys.outputTokens])
    let reasoning = ensureNumber(record[LogKeys.reasoningOutputTokens])
    let total = ensureNumber(record[LogKeys.totalTokens])

    guard let input, let output else { return nil }

    let totalTokens = (total ?? 0) > 0 ? total ?? 0 : input + output

    return RawUsage(
        inputTokens: input,
        cachedInputTokens: cached ?? 0,
        outputTokens: output,
        reasoningOutputTokens: reasoning ?? 0,
        totalTokens: totalTokens
    )
}

private func subtractRawUsage(current: RawUsage, previous: RawUsage?) -> RawUsage {
    return RawUsage(
        inputTokens: max(0, current.inputTokens - (previous?.inputTokens ?? 0)),
        cachedInputTokens: max(0, current.cachedInputTokens - (previous?.cachedInputTokens ?? 0)),
        outputTokens: max(0, current.outputTokens - (previous?.outputTokens ?? 0)),
        reasoningOutputTokens: max(0, current.reasoningOutputTokens - (previous?.reasoningOutputTokens ?? 0)),
        totalTokens: max(0, current.totalTokens - (previous?.totalTokens ?? 0))
    )
}

private func convertToDelta(_ raw: RawUsage) -> DeltaUsage {
    let cached = min(raw.cachedInputTokens, raw.inputTokens)
    return DeltaUsage(
        inputTokens: raw.inputTokens,
        cachedInputTokens: cached,
        outputTokens: raw.outputTokens,
        reasoningOutputTokens: raw.reasoningOutputTokens,
        totalTokens: raw.totalTokens > 0 ? raw.totalTokens : raw.inputTokens + raw.outputTokens
    )
}

private func ensureNumber(_ value: Any?) -> Int? {
    if let intValue = value as? Int { return intValue }
    if let doubleValue = value as? Double { return Int(doubleValue) }
    if let stringValue = value as? String {
        if let intValue = Int(stringValue) { return intValue }
        if let doubleValue = Double(stringValue) { return Int(doubleValue) }
    }
    return nil
}

private func nonEmptyString(_ value: Any?) -> String? {
    guard let stringValue = value as? String else { return nil }
    let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
}
