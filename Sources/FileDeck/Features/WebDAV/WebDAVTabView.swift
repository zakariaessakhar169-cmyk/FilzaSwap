import SwiftUI

/// WebDAV tab: start/stop the local server, show addresses, configure auth,
/// port and served folder.
struct WebDAVTabView: View {
    @Environment(\.accent) private var accent
    @ObservedObject var prefs = PreferencesStore.shared
    @ObservedObject var server = WebDAVServer.shared
    @ObservedObject var priv = PrivilegeManager.shared

    @State private var portText = "11111"
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    statusCard
                    credentialsCard
                    networkCard
                    if !priv.broadAccess { limitationCard }
                }
                .padding()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("WebDAV")
            .onAppear { portText = String(prefs.webdavPort) }
        }
        .navigationViewStyle(.stack)
    }

    private var statusCard: some View {
        VStack(spacing: 12) {
            HStack {
                Circle()
                    .fill(server.running ? Color.green : AppTheme.secondaryText)
                    .frame(width: 10, height: 10)
                Text(server.running ? "Server running" : "Server stopped")
                    .font(.headline)
                Spacer()
                Toggle("", isOn: Binding(get: { server.running }, set: toggleServer))
                    .labelsHidden().tint(accent)
            }
            Divider().overlay(Color.white.opacity(0.08))
            if server.running {
                ForEach(server.addressLines, id: \.self) { line in
                    HStack {
                        Image(systemName: "wifi").foregroundStyle(accent)
                        Text(line).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = line
                            Haptics.light()
                        } label: { Image(systemName: "doc.on.doc") }
                    }
                }
                Text(server.statusLine).font(.caption).foregroundStyle(AppTheme.secondaryText)
            } else {
                Text("Start the server and open the address in any WebDAV client or browser on the same Wi-Fi.")
                    .font(.caption).foregroundStyle(AppTheme.secondaryText)
            }
            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(AppTheme.destructive)
            }
        }
        .glassCard()
    }

    private var credentialsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Authentication").font(.headline)
            Toggle("Require username / password", isOn: $prefs.webdavUseAuth).tint(accent)
            if prefs.webdavUseAuth {
                TextField("Username", text: $prefs.webdavUser)
                    .textFieldStyle(.roundedBorder)
                SecureField("Password", text: $prefs.webdavPass)
                    .textFieldStyle(.roundedBorder)
            }
            Text("Port")
                .font(.headline).padding(.top, 4)
            TextField("11111", text: $portText)
                .keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                .onChange(of: portText) { newValue in
                    if let v = Int(newValue), (1024...65535).contains(v) { prefs.webdavPort = v }
                }
            Text("Allowed range 1024–65535; default 11111.")
                .font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .glassCard()
    }

    private var networkCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Served folder").font(.headline)
            Picker("Folder", selection: $prefs.webdavRoot) {
                Text("Documents").tag("Documents")
                Text("Tmp").tag("Tmp")
                Text("Caches").tag("Caches")
                if priv.broadAccess { Text("Root / (unsandboxed)").tag("/") }
            }
            .pickerStyle(.menu)
            Text("Read, write, upload, download, create folders, rename and delete are supported while the server runs.")
                .font(.caption).foregroundStyle(AppTheme.secondaryText)
            Text("Compatible clients: Files (Connect to Server), Finder → Go → Connect to Server, Cyberduck, Infuse, FE File Explorer, any modern browser.")
                .font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .glassCard()
    }

    private var limitationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Stock sandbox profile", systemImage: "lock.shield")
                .font(.headline).foregroundStyle(AppTheme.destructive)
            Text(priv.limitationNote)
                .font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .glassCard()
    }

    private func toggleServer(_ on: Bool) {
        Haptics.medium()
        if on {
            let fallback = FileSystemService.shared.documentsURL
            let root: URL
            if prefs.webdavRoot == "/", !priv.broadAccess {
                root = fallback
            } else {
                root = FileSystemService.shared.resolve(path: prefs.webdavRoot) ?? fallback
            }
            do {
                try server.start(root: root, port: prefs.webdavPort,
                                 user: prefs.webdavUser, password: prefs.webdavPass,
                                 useAuth: prefs.webdavUseAuth)
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
                Haptics.error()
            }
        } else {
            server.stop()
        }
    }
}
