import WidgetKit
import SwiftUI

struct CodexUsageEntry: TimelineEntry {
    let date: Date
    let payload: CodexUsagePayload?
}

struct CodexUsageProvider: TimelineProvider {
    func placeholder(in context: Context) -> CodexUsageEntry {
        CodexUsageEntry(date: Date(), payload: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (CodexUsageEntry) -> Void) {
        let payload = CodexUsageStore.load()
        completion(CodexUsageEntry(date: Date(), payload: payload))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CodexUsageEntry>) -> Void) {
        let payload = CodexUsageStore.load()
        let entry = CodexUsageEntry(date: Date(), payload: payload)
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct CodexUsageWidgetEntryView: View {
    let entry: CodexUsageEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Codex 今日用量")
                .font(.headline)

            if let snapshot = entry.payload?.snapshot {
                Text(CodexUsageFormatting.formatCost(snapshot.totalCost))
                    .font(.title2)
                Text("Tokens \(CodexUsageFormatting.formatTokens(snapshot.totalTokens))")
                    .font(.subheadline)
                Text("输入 \(CodexUsageFormatting.formatTokens(snapshot.inputTokens)) · 输出 \(CodexUsageFormatting.formatTokens(snapshot.outputTokens))")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if family != .systemSmall, !snapshot.modelsUsed.isEmpty {
                    Text("模型 \(modelsSummary(from: snapshot.modelsUsed))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if family != .systemSmall, let weekSnapshot = entry.payload?.weekSnapshot {
                    Divider()
                    Text("本周 \(CodexUsageFormatting.formatCost(weekSnapshot.totalCost))")
                        .font(.caption)
                    Text("Tokens \(CodexUsageFormatting.formatTokens(weekSnapshot.totalTokens))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if let updatedAt = entry.payload?.updatedAt {
                    Text("更新 \(CodexUsageFormatting.formatRelative(updatedAt))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else if let error = entry.payload?.errorMessage {
                Text("获取失败")
                    .font(.subheadline)
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("暂无数据")
                    .font(.subheadline)
                Text("打开主应用刷新")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(12)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func modelsSummary(from models: [String]) -> String {
        let sorted = models.sorted()
        let shown = sorted.prefix(2)
        let suffixCount = max(0, sorted.count - shown.count)
        let base = shown.joined(separator: ", ")
        if suffixCount > 0 {
            return "\(base) +\(suffixCount)"
        }
        return base
    }
}

struct CodexUsageWidget: Widget {
    let kind: String = "CodexUsageWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CodexUsageProvider()) { entry in
            CodexUsageWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Codex 使用量")
        .description("显示今天的 Codex 使用量与成本。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#Preview(as: .systemSmall) {
    CodexUsageWidget()
} timeline: {
    CodexUsageEntry(date: Date(), payload: CodexUsageStore.load())
}
