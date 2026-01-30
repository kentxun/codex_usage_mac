import AppKit
import Foundation
import WidgetKit

@MainActor
final class UsageViewModel: ObservableObject {
    @Published var payload: CodexUsagePayload? = CodexUsageStore.load()
    @Published var isRefreshing = false
    @Published var codexFolderPath: String? = CodexUsageLogAccess.storedPath()
    @Published var accessError: String?

    private var timer: Timer?
    private var hasStarted = false

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        codexFolderPath = CodexUsageLogAccess.storedPath()
        refreshIfNeeded()
        scheduleTimer()
    }

    func refresh() {
        Task {
            await refreshNow()
        }
    }

    private func refreshIfNeeded() {
        guard payload == nil else { return }
        refresh()
    }

    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    private func refreshNow() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        let newPayload = await CodexUsageFetcher.fetchAndStore()
        payload = newPayload
        isRefreshing = false
    }

    func chooseCodexFolder() {
        let panel = NSOpenPanel()
        panel.title = "选择 Codex 日志目录"
        panel.prompt = "授权访问"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser

        let result = panel.runModal()
        guard result == .OK, let url = panel.url else { return }

        do {
            try CodexUsageLogAccess.saveBookmark(for: url)
            codexFolderPath = url.path
            accessError = nil
            refresh()
        } catch {
            accessError = "无法保存访问权限：\(error.localizedDescription)"
        }
    }

    static func preview() -> UsageViewModel {
        let vm = UsageViewModel()
        let snapshot = CodexUsageSnapshot(
            date: "2026-01-30",
            inputTokens: 12000,
            outputTokens: 8000,
            cacheCreationTokens: 0,
            cacheReadTokens: 0,
            totalTokens: 20000,
            totalCost: 1.23,
            modelsUsed: ["gpt-4.1", "gpt-4.1-mini"]
        )
        let weekSnapshot = CodexUsageSnapshot(
            date: "01/27 ~ 02/02",
            inputTokens: 52000,
            outputTokens: 1800,
            cacheCreationTokens: 0,
            cacheReadTokens: 46000,
            totalTokens: 53800,
            totalCost: 2.45,
            modelsUsed: ["gpt-5.2-codex"]
        )
        vm.payload = CodexUsagePayload(
            snapshot: snapshot,
            weekSnapshot: weekSnapshot,
            updatedAt: Date(),
            errorMessage: nil,
            warnings: ["价格表可在 CodexUsagePricing.swift 中更新"],
            rawOutput: nil
        )
        return vm
    }
}
