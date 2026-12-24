import SwiftUI

/// Deep-black modern theme: glass cards, one accent, spring motion.
enum AppTheme {
    static let background = Color(red: 0.018, green: 0.018, blue: 0.028)
    static let cardFill = Color.white.opacity(0.055)
    static let cardStroke = Color.white.opacity(0.09)
    static let primaryText = Color.white
    static let secondaryText = Color(white: 0.62)
    static let destructive = Color(red: 0.96, green: 0.30, blue: 0.36)
    static let radius: CGFloat = 18
    static let spacing: CGFloat = 14
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.82)
    static let gentleSpring = Animation.spring(response: 0.6, dampingFraction: 0.9)
}

private struct AccentKey: EnvironmentKey {
    static let defaultValue = Color.indigo
}

extension EnvironmentValues {
    var accent: Color {
        get { self[AccentKey.self] }
        set { self[AccentKey.self] = newValue }
    }
}

struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = AppTheme.radius
    func body(content: Content) -> some View {
        content
            .padding(AppTheme.spacing)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppTheme.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(AppTheme.cardStroke, lineWidth: 0.7)
            )
    }
}

extension View {
    func glassCard(_ radius: CGFloat = AppTheme.radius) -> some View {
        modifier(GlassCard(cornerRadius: radius))
    }
}

/// Human-friendly byte formatting shared across views.
enum Formatters {
    static func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }
    static func date(_ d: Date?) -> String {
        guard let d = d else { return "—" }
        let f = DateFormatter()
        f.dateStyle = .short; f.timeStyle = .short
        return f.string(from: d)
    }
}
