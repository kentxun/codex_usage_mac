import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var viewModel: UsageViewModel
    @State private var selectedPeriod: UsagePeriod = .today

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            accessSection

            if let payload = viewModel.payload {
                if let snapshot = selectedSnapshot(from: payload) {
                    summaryCard(snapshot: snapshot, period: selectedPeriod)
                } else {
                    emptyCard(title: "暂无数据", message: "请先刷新或确认 Codex 日志已生成。")
                }

                if let error = payload.errorMessage, !error.isEmpty {
                    errorCard(message: error)
                }

                if let warnings = payload.warnings, !warnings.isEmpty {
                    infoCard(title: "提示", message: warnings.joined(separator: "；"))
                }
            } else {
                emptyCard(title: "尚未读取到使用量数据", message: "请授权日志目录并刷新。")
            }

            Spacer()
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 360)
    }
}

#Preview {
    ContentView()
        .environmentObject(UsageViewModel.preview())
}

private enum UsagePeriod: String, CaseIterable, Identifiable {
    case today = "今天"
    case week = "本周"

    var id: String { rawValue }
}

private extension ContentView {
    var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Codex 使用量")
                        .font(.title2.bold())
                    if let updatedAt = viewModel.payload?.updatedAt {
                        Text("更新于 \(CodexUsageFormatting.formatDateTime(updatedAt)) · \(CodexUsageFormatting.formatRelative(updatedAt))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if viewModel.isRefreshing {
                    ProgressView()
                        .scaleEffect(0.8)
                }
                Button("刷新") {
                    viewModel.refresh()
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            Picker("周期", selection: $selectedPeriod) {
                ForEach(UsagePeriod.allCases) { period in
                    Text(period.rawValue).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 220)
        }
    }

    var accessSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            let needsAuthorization = viewModel.codexFolderPath == nil
                || viewModel.accessError != nil
                || (viewModel.payload?.errorMessage?.contains("授权") ?? false)
                || (viewModel.payload?.errorMessage?.contains("权限") ?? false)

            if let path = viewModel.codexFolderPath, !needsAuthorization {
                Text("日志目录：\(path)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("尚未授权 Codex 日志目录（通常是 ~/.codex）")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("授权访问日志目录") {
                    viewModel.chooseCodexFolder()
                }
            }

            if let accessError = viewModel.accessError {
                Text(accessError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    func selectedSnapshot(from payload: CodexUsagePayload) -> CodexUsageSnapshot? {
        switch selectedPeriod {
        case .today:
            return payload.snapshot
        case .week:
            return payload.weekSnapshot
        }
    }

    func summaryCard(snapshot: CodexUsageSnapshot, period: UsagePeriod) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(period.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(snapshot.date)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(CodexUsageFormatting.formatCost(snapshot.totalCost))
                    .font(.title.bold())
            }

            Text("Tokens \(CodexUsageFormatting.formatTokens(snapshot.totalTokens))")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                metricView(title: "输入", value: CodexUsageFormatting.formatTokens(snapshot.inputTokens))
                metricView(title: "输出", value: CodexUsageFormatting.formatTokens(snapshot.outputTokens))
                metricView(title: "缓存输入", value: CodexUsageFormatting.formatTokens(snapshot.cacheReadTokens))
                metricView(title: "模型数", value: "\(snapshot.modelsUsed.count)")
            }

            if !snapshot.modelsUsed.isEmpty {
                Text("模型：\(snapshot.modelsUsed.joined(separator: ", "))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.quaternary))
    }

    func metricView(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func emptyCard(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.quaternary))
    }

    func errorCard(message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.red)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.red.opacity(0.08)))
    }

    func infoCard(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.tertiary))
    }
}
