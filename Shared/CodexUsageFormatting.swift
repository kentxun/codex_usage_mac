import Foundation

enum CodexUsageFormatting {
    private static func makeTokenFormatter() -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }

    private static func makeCostFormatter() -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.currencyCode = "USD"
        formatter.currencySymbol = "$"
        formatter.maximumFractionDigits = 4
        return formatter
    }

    private static func makeDateFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }

    private static func makeRelativeFormatter() -> RelativeDateTimeFormatter {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }

    static func formatTokens(_ value: Int) -> String {
        makeTokenFormatter().string(from: NSNumber(value: value)) ?? "0"
    }

    static func formatCost(_ value: Double) -> String {
        makeCostFormatter().string(from: NSNumber(value: value)) ?? "$0"
    }

    static func formatDateTime(_ date: Date) -> String {
        makeDateFormatter().string(from: date)
    }

    static func formatRelative(_ date: Date) -> String {
        makeRelativeFormatter().localizedString(for: date, relativeTo: Date())
    }
}
