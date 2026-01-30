import Foundation
import WidgetKit

enum CodexUsageFetcher {
    private struct SnapshotResult {
        let snapshot: CodexUsageSnapshot
        let weekSnapshot: CodexUsageSnapshot?
        let warnings: [String]
    }

    static func fetchAndStore() async -> CodexUsagePayload {
        do {
            let result = try fetchSnapshot()
            let payload = CodexUsagePayload(
                snapshot: result.snapshot,
                weekSnapshot: result.weekSnapshot,
                updatedAt: Date(),
                errorMessage: nil,
                warnings: result.warnings,
                rawOutput: nil
            )
            CodexUsageStore.save(payload)
            WidgetCenter.shared.reloadAllTimelines()
            return payload
        } catch {
            let payload = CodexUsagePayload(
                snapshot: nil,
                weekSnapshot: nil,
                updatedAt: Date(),
                errorMessage: error.localizedDescription,
                warnings: nil,
                rawOutput: nil
            )
            CodexUsageStore.save(payload)
            WidgetCenter.shared.reloadAllTimelines()
            return payload
        }
    }

    private static func fetchSnapshot() throws -> SnapshotResult {
        guard let logURL = try CodexUsageLogAccess.resolveBookmark() else {
            throw CodexUsageError.missingLogDirectory
        }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: logURL.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw CodexUsageError.invalidLogDirectory
        }

        let accessGranted = logURL.startAccessingSecurityScopedResource()
        defer {
            if accessGranted {
                logURL.stopAccessingSecurityScopedResource()
            }
        }

        guard accessGranted else {
            throw CodexUsageError.permissionDenied
        }

        let summary = try CodexUsageLogReader.loadDailySummary(from: logURL)
        guard !summary.daily.isEmpty else {
            if summary.tokenEventCount == 0 {
                throw CodexUsageError.noTokenEvents
            }
            throw CodexUsageError.noData
        }

        let today = CodexUsageDateFormatting.todayString()
        let entry = summary.daily.first(where: { $0.date == today })
            ?? summary.daily.sorted(by: { $0.date < $1.date }).last

        guard let resolved = entry else {
            throw CodexUsageError.noData
        }

        var warnings: [String] = []
        if !summary.unknownModels.isEmpty {
            let list = summary.unknownModels.sorted().joined(separator: ", ")
            warnings.append("以下模型未配置价格，已忽略成本：\(list)")
        }

        let totalTokens = resolved.inputTokens + resolved.outputTokens

        let snapshot = CodexUsageSnapshot(
            date: resolved.date,
            inputTokens: resolved.inputTokens,
            outputTokens: resolved.outputTokens,
            cacheCreationTokens: resolved.cacheCreationTokens,
            cacheReadTokens: resolved.cacheReadTokens,
            totalTokens: totalTokens,
            totalCost: resolved.totalCost,
            modelsUsed: Array(resolved.modelsUsed).sorted()
        )

        let weekSnapshot = CodexUsageDateFormatting.makeWeekSnapshot(from: summary.daily)

        return SnapshotResult(snapshot: snapshot, weekSnapshot: weekSnapshot, warnings: warnings)
    }
}

enum CodexUsageError: LocalizedError {
    case missingLogDirectory
    case invalidLogDirectory
    case permissionDenied
    case noTokenEvents
    case noData

    var errorDescription: String? {
        switch self {
        case .missingLogDirectory:
            return "请在主应用中授权 Codex 日志目录（通常是 ~/.codex）。"
        case .invalidLogDirectory:
            return "选定的目录无效，请重新授权 Codex 日志目录。"
        case .permissionDenied:
            return "没有读取日志目录的权限，请重新授权。"
        case .noTokenEvents:
            return "日志中未找到 token_count 记录，请选择 ~/.codex 或 ~/.codex/sessions。"
        case .noData:
            return "未找到 Codex 使用量数据。"
        }
    }
}

enum CodexUsageDateFormatting {
    static func todayString() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    static func makeWeekSnapshot(from daily: [CodexUsageDailyAggregate]) -> CodexUsageSnapshot? {
        guard !daily.isEmpty else { return nil }
        guard let dateInterval = Calendar.current.dateInterval(of: .weekOfYear, for: Date()) else { return nil }
        let start = dateInterval.start
        guard let end = Calendar.current.date(byAdding: .day, value: 6, to: start) else { return nil }

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = TimeZone.current
        dayFormatter.dateFormat = "yyyy-MM-dd"

        let rangeLabel = "\(formatShortDate(start)) ~ \(formatShortDate(end))"

        var aggregate = CodexUsageDailyAggregate(
            date: dayFormatter.string(from: start),
            inputTokens: 0,
            outputTokens: 0,
            cacheReadTokens: 0,
            cacheCreationTokens: 0,
            totalCost: 0,
            modelsUsed: []
        )

        for entry in daily {
            guard let entryDate = dayFormatter.date(from: entry.date) else { continue }
            if entryDate < start || entryDate > end { continue }
            aggregate.inputTokens += entry.inputTokens
            aggregate.outputTokens += entry.outputTokens
            aggregate.cacheReadTokens += entry.cacheReadTokens
            aggregate.cacheCreationTokens += entry.cacheCreationTokens
            aggregate.totalCost += entry.totalCost
            aggregate.modelsUsed.formUnion(entry.modelsUsed)
        }

        if aggregate.inputTokens == 0,
           aggregate.outputTokens == 0,
           aggregate.cacheReadTokens == 0,
           aggregate.cacheCreationTokens == 0,
           aggregate.totalCost == 0,
           aggregate.modelsUsed.isEmpty {
            return nil
        }

        let totalTokens = aggregate.inputTokens + aggregate.outputTokens

        return CodexUsageSnapshot(
            date: rangeLabel,
            inputTokens: aggregate.inputTokens,
            outputTokens: aggregate.outputTokens,
            cacheCreationTokens: aggregate.cacheCreationTokens,
            cacheReadTokens: aggregate.cacheReadTokens,
            totalTokens: totalTokens,
            totalCost: aggregate.totalCost,
            modelsUsed: Array(aggregate.modelsUsed).sorted()
        )
    }

    private static func formatShortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }
}
