import UIKit

/// Central haptic feedback: light taps for navigation/selection, medium for
/// commits, success/warning for destructive or gated outcomes.
enum Haptics {
    static func light() {
        let g = UIImpactFeedbackGenerator(style: .light); g.prepare()
        g.impactOccurred(intensity: 0.55)
    }
    static func medium() {
        let g = UIImpactFeedbackGenerator(style: .medium); g.prepare()
        g.impactOccurred(intensity: 0.7)
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
