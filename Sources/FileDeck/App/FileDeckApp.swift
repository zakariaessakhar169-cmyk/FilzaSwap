import SwiftUI

@main
struct FileDeckApp: App {
    @StateObject private var prefs = PreferencesStore.shared
    @StateObject private var priv = PrivilegeManager.shared

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(prefs)
                .environmentObject(priv)
                .environment(\.accent, prefs.accent.color)
                .preferredColorScheme(.dark)
                .tint(prefs.accent.color)
        }
    }
}
