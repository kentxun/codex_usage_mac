import AppKit
import SwiftUI

struct CodexStatusBarLabel: View {
    @EnvironmentObject private var viewModel: UsageViewModel

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "terminal")
            Text(labelText)
                .monospacedDigit()
        }
        .font(.system(size: 12, weight: .semibold))
        .onAppear {
            viewModel.start()
        }
    }

    private var labelText: String {
        let costText = viewModel.payload?.snapshot
            .map { CodexUsageFormatting.formatCost($0.totalCost) } ?? "--"
        return "Codex 用量 \(costText)"
    }
}

struct CodexStatusBarMenu: View {
    @EnvironmentObject private var viewModel: UsageViewModel

    var body: some View {
        Group {
            Text("Codex 今日开销 \(currentCostText)")
                .disabled(true)

            if let updatedAt = viewModel.payload?.updatedAt {
                Text("更新 \(CodexUsageFormatting.formatRelative(updatedAt))")
                    .disabled(true)
            }

            Divider()

            Button("刷新") {
                viewModel.refresh()
            }
            .keyboardShortcut("r", modifiers: .command)

            Button("打开主窗口") {
                openMainWindow()
            }

            Button("退出") {
                NSApp.terminate(nil)
            }
        }
    }

    private var currentCostText: String {
        if let snapshot = viewModel.payload?.snapshot {
            return CodexUsageFormatting.formatCost(snapshot.totalCost)
        }
        if let error = viewModel.payload?.errorMessage, !error.isEmpty {
            return error
        }
        return "--"
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.canBecomeKey && !$0.isMiniaturized }) {
            window.makeKeyAndOrderFront(nil)
            return
        }
        NSApp.sendAction(#selector(NSWindow.makeKeyAndOrderFront(_:)), to: nil, from: nil)
    }
}
