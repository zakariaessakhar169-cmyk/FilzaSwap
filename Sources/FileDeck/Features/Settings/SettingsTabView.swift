import SwiftUI
import UniformTypeIdentifiers

struct SettingsTabView: View {
    @Environment(\.accent) private var accent
    @ObservedObject private var prefs = PreferencesStore.shared
    @ObservedObject private var priv = PrivilegeManager.shared
    @ObservedObject private var hotdog = HotdogAccessManager.shared
    @State private var carrierPicker = false
    @State private var hotdogMessage: String?
    @State private var showLog = false

    var body: some View {
        NavigationView {
            Form {
                hotdogSection
                appearanceSection
                browserSection
                webdavSection
                aboutSection
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .fileImporter(isPresented: $carrierPicker, allowedContentTypes: [.folder]) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        hotdogMessage = hotdog.setCarrier(url: url)
                            ? "Carrier saved. Now tap Test access."
                            : "That folder has no FileProvider bookmark. Pick a folder under On My iPhone or iCloud Drive."
                    }
                case .failure(let e): hotdogMessage = e.localizedDescription
                }
            }
            .sheet(isPresented: $showLog) {
                NavigationView {
                    ScrollView { Text(hotdog.logText.isEmpty ? "No hotd0g log yet." : hotdog.logText)
                        .font(.system(.caption2, design: .monospaced)).textSelection(.enabled).padding() }
                    .navigationTitle("hotd0g log")
                }
            }
            .alert(item: Binding<AlertMessage?>(get: { hotdogMessage.map { AlertMessage(text: $0) } },
                                                 set: { hotdogMessage = $0?.text })) { msg in
                Alert(title: Text("hotd0g"), message: Text(msg.text), dismissButton: .default(Text("OK")))
            }
        }
        .navigationViewStyle(.stack)
    }

    private var hotdogSection: some View {
        Section("hotd0g access (iOS 15–18)") {
            infoRow("Profile", value: priv.tier.label)
            infoRow("Carrier", value: hotdog.carrierState.label)
            Text(hotdog.status).font(.caption).foregroundStyle(AppTheme.secondaryText)
            if let problem = hotdog.identityProblem {
                Text(problem).font(.caption).foregroundStyle(AppTheme.destructive)
            }
            if hotdog.needsCarrier {
                Button { carrierPicker = true } label: {
                    Label("Pick carrier folder (On My iPhone)", systemImage: "folder.badge.plus")
                }
                Text("iOS 18 needs this once. The folder is not read; only its FileProvider bookmark is kept.")
                    .font(.caption).foregroundStyle(AppTheme.secondaryText)
            }
            Button {
                hotdog.probeContainers { _, detail in hotdogMessage = detail }
            } label: {
                if hotdog.probing { ProgressView() }
                else { Label("Test access (list app containers)", systemImage: "checkmark.shield") }
            }.disabled(hotdog.probing)
            Button { showLog = true } label: { Label("hotd0g log", systemImage: "doc.text.magnifyingglass") }
            Button(role: .destructive) { hotdog.reset(); hotdogMessage = "Grants released. Test access to re-grant." } label: {
                Label("Reset grants", systemImage: "arrow.counterclockwise")
            }
            Text("Signing must keep application-identifier = TEAMID.<installed bundle ID> (AltStore/SideStore/Sideloadly, or ESign/Feather with a matching, non-wildcard profile). hotd0g is not root: /var itself stays refused.")
                .font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Text("Accent color").foregroundStyle(AppTheme.secondaryText)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 10) {
                ForEach(AccentColor.allCases) { color in
                    Circle()
                        .fill(color.color)
                        .frame(width: 28, height: 28)
                        .overlay(Group {
                            if prefs.accent == color { Circle().stroke(.white, lineWidth: 2) }
                        })
                        .onTapGesture { prefs.accent = color; Haptics.light() }
                }
            }
            Picker("Default view", selection: $prefs.defaultView) {
                Text("List").tag(BrowserViewMode.list)
                Text("Grid").tag(BrowserViewMode.grid)
            }
            .pickerStyle(.segmented)
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private var browserSection: some View {
        Section("Browser") {
            Toggle("Show hidden files", isOn: $prefs.showHidden)
            Picker("Start path", selection: $prefs.startPath) {
                Text("Documents").tag("Documents")
                Text("Tmp").tag("Tmp")
                Text("Caches").tag("Caches")
                Text("Inbox").tag("Inbox")
                Text("iCloud Drive").tag("iCloud")
                Text("App Data (hotd0g)").tag("App Data")
            }
            Picker("Default sort", selection: $prefs.sortOption) {
                ForEach(SortOption.allCases) { Text($0.label).tag($0) }
            }
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private var webdavSection: some View {
        Section("WebDAV") {
            Toggle("Require authentication", isOn: $prefs.webdavUseAuth)
            if prefs.webdavUseAuth {
                TextField("Username", text: $prefs.webdavUser)
                SecureField("Password", text: $prefs.webdavPass)
            }
            Stepper("Port: \(prefs.webdavPort)", value: $prefs.webdavPort, in: 1024...65535)
            Picker("Served folder", selection: $prefs.webdavRoot) {
                Text("Documents").tag("Documents")
                Text("Tmp").tag("Tmp")
                Text("Caches").tag("Caches")
                if priv.unsandboxedAccess { Text("Root /").tag("/") }
            }
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private var aboutSection: some View {
        Section("About") {
            infoRow("Profile", value: priv.tier.label)
            infoRow("Effective UID", value: String(priv.euid))
            infoRow("Version", value:
                (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0")
            Text(priv.limitationNote).font(.caption).foregroundStyle(AppTheme.secondaryText)
            NavigationLink("Feature matrix (hotd0g / TrollStore / Jailbreak)") {
                AboutMatrixView()
            }
            Button(role: .destructive) {
                if let bundleID = Bundle.main.bundleIdentifier {
                    UserDefaults.standard.removePersistentDomain(forName: bundleID)
                }
            } label: { Text("Reset all preferences") }
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private func infoRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label); Spacer(); Text(value).foregroundStyle(AppTheme.secondaryText)
        }
    }
}

/// In-app summary of which features require which profile.
struct AboutMatrixView: View {
    var body: some View {
        List {
                row("App/data/group containers", "hotd0g (iOS 15–18) · TrollStore · Jailbreak")
                row("Whole-filesystem root browsing", "Jailbreak (full) · TrollStore partial · hotd0g: /var refused")
                row("chmod (permissions)", "Container stock · broad on TrollStore/JB")
                row("chown (owner/group)", "Jailbreak")
                row("Install .deb (dpkg)", "Jailbreak")
                row("Install .ipa / .tipa", "TrollStore or jailbreak")
                row("Rebuild icon cache (uicache)", "Jailbreak · TrollStore helper partial")
                row("System / app-log cleaning", "Jailbreak")
                row("WebDAV read/write server", "All profiles (folder scope varies)")
                row("Built-in viewers", "All profiles")
        }
        .navigationTitle("Compatibility")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ feature: String, _ requirement: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(feature).font(.callout)
            Text(requirement).font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
    }
}
