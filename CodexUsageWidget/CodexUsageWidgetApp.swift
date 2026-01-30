import SwiftUI

@main
struct CodexUsageWidgetApp: App {
    @StateObject private var viewModel = UsageViewModel()

    var body: some Scene {
        MenuBarExtra {
            CodexStatusBarMenu()
                .environmentObject(viewModel)
        } label: {
            CodexStatusBarLabel()
                .environmentObject(viewModel)
        }
        .menuBarExtraStyle(.menu)

        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .onAppear {
                    viewModel.start()
                }
        }
        .windowStyle(.automatic)
    }
}
