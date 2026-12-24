import SwiftUI

/// Root tab bar: Files · Apps · Cleaner · WebDAV · Settings.
/// Favorites live inside the Files tab home screen.
struct RootTabView: View {
    var body: some View {
        TabView {
            FilesBrowserView(model: FilesModel())
                .tabItem { Label("Files", systemImage: "folder.fill") }
            AppsTabView()
                .tabItem { Label("Apps", systemImage: "square.stack.3d.up.fill") }
            CleanerTabView()
                .tabItem { Label("Cleaner", systemImage: "sparkles") }
            WebDAVTabView()
                .tabItem { Label("WebDAV", systemImage: "wifi") }
            SettingsTabView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}
