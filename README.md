# Codex Usage Widget (macOS 14+)

这个项目在 macOS 14+ 上提供一个桌面 Widget，用于显示 **Codex 今日使用量**。数据直接解析本机 `~/.codex` 里的会话 JSONL 日志（与 `@ccusage/codex` 的数据源一致），不再依赖运行 `npx`。

## 快速开始

1. 生成 Xcode 工程（如已生成可跳过）
   ```bash
   ruby scripts/generate_project.rb
   ```
2. 用 Xcode 26 打开 `CodexUsageWidget.xcodeproj`。
3. 在 **Signing & Capabilities** 中配置：
   - 选择你的 Team。
   - 修改 `CodexUsageWidget` 与 `CodexUsageWidgetExtension` 的 Bundle ID。
   - 添加 **App Groups** 能力，新增并使用同一个 App Group ID。
   - 确认主应用开启 **App Sandbox** 与 **User Selected File (Read-Only)**。
4. 同步更新 App Group ID：
   - `CodexUsageWidget/CodexUsageWidget.entitlements`
   - `CodexUsageWidgetExtension/CodexUsageWidgetExtension.entitlements`
   - `Shared/CodexUsageStore.swift` 中 `appGroupID`
5. 运行主应用 `CodexUsageWidget`，在界面里授权 `~/.codex` 目录访问权限，然后在桌面添加 Widget。

## 运行要求

- macOS 14+
- 已使用 Codex CLI，且本机存在 `~/.codex` 日志目录

## 使用说明

- 主应用默认每 5 分钟刷新一次用量，并调用 `WidgetCenter` 通知小组件更新。
- 你可以在主应用里点击 **刷新** 立即更新。
- 价格计算使用内置价格表，位置：`Shared/CodexUsagePricing.swift`（如有新模型请补充）。

## 常见问题

- **Widget 没有数据**：
  - 先打开主应用点击刷新。
  - 确认 App Group ID 一致。
  - 确认已授权 `~/.codex` 目录。

## 目录结构

- `CodexUsageWidget/`：主应用
- `CodexUsageWidgetExtension/`：Widget Extension
- `Shared/`：共享模型与存储
- `scripts/generate_project.rb`：生成 Xcode 项目
