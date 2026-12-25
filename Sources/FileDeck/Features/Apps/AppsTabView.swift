import SwiftUI
import UniformTypeIdentifiers

struct AppsTabView: View {
    @Environment(\.accent) private var accent
    @StateObject private var service = AppListService.shared
    @ObservedObject private var priv = PrivilegeManager.shared
    @State private var selected: AppEntry?
    @State private var importShown = false
    @State private var importShare: [URL] = []
    @State private var message: String?

    var body: some View {
        NavigationView {
            List {
                if service.loading {
                    HStack { ProgressView(); Text("Scanning containers…").foregroundStyle(AppTheme.secondaryText) }
                }
                if let msg = service.message {
                    Text(msg).font(.caption).foregroundStyle(AppTheme.destructive).glassCard()
                        .listRowBackground(Color.clear)
                }
                if !priv.broadAccess { limitationCard }
                Section("Installed · \(service.entries.count)") {
                    ForEach(service.entries) { entry in
                        Button { selected = entry } label: { row(entry) }
                    }
                }
            }
            .background(AppTheme.background)
            .navigationTitle("Apps")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { importShown = true } label: { Label("Install package", systemImage: "square.and.arrow.down") }
                }
            }
            .sheet(item: $selected) { entry in AppDetailView(entry: entry, service: service) }
            .fileImporter(isPresented: $importShown,
                          allowedContentTypes: [.item],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { importShare = urls }
            }
            .sheet(isPresented: Binding(get: { !importShare.isEmpty },
                                         set: { if !$0 { importShare = [] } })) {
                ShareSheet(urls: importShare)
            }
            .onAppear { service.load() }
            .alert(item: Binding<AlertMessage?>(get: { message.map { AlertMessage(text: $0) } },
                                                 set: { message = $0?.text })) { msg in
                Alert(title: Text("Apps"), message: Text(msg.text), dismissButton: .default(Text("OK")))
            }
        }
        .navigationViewStyle(.stack)
    }

    private func row(_ entry: AppEntry) -> some View {
        HStack(spacing: 12) {
            if let data = entry.iconData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().frame(width: 44, height: 44).cornerRadius(10)
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(accent.opacity(0.18))
                    .frame(width: 44, height: 44)
                    .overlay(Text(String(entry.name.prefix(1))).font(.headline).foregroundStyle(accent))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).foregroundStyle(.primary)
                Text(entry.id).font(.caption).foregroundStyle(AppTheme.secondaryText).lineLimit(1)
                Text("v\(entry.version) · \(FileItem.byteCount(entry.size))")
                    .font(.caption2).foregroundStyle(AppTheme.secondaryText)
            }
            Spacer()
            if entry.isSystem { Text("system").font(.caption2).foregroundStyle(.secondary) }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var limitationCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("hotd0g setup", systemImage: "lock.shield").foregroundStyle(AppTheme.destructive)
            Text(priv.limitationNote).font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .glassCard()
        .listRowBackground(Color.clear)
    }
}

struct AppDetailView: View {
    let entry: AppEntry
    @ObservedObject var service: AppListService
    @Environment(\.accent) private var accent
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var priv = PrivilegeManager.shared
    @State private var message: String?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    pathsCard
                    actionsCard
                }
                .padding()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(entry.name)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert(item: Binding<AlertMessage?>(get: { message.map { AlertMessage(text: $0) } },
                                                 set: { message = $0?.text })) { msg in
                Alert(title: Text(entry.name), message: Text(msg.text), dismissButton: .default(Text("OK")))
            }
        }
    }

    private var pathsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Paths").font(.headline)
            pathRow("Bundle", entry.bundleURL)
            pathRow("Data container", entry.dataURL)
            ForEach(entry.groupURLs, id: \.self) { pathRow("App group", $0) }
            if let data = entry.dataURL {
                NavigationLink { FilesBrowserView(model: FilesModel(startURL: data)) } label: {
                    Label("Open live data container", systemImage: "folder")
                }
            }
            if let bundle = entry.bundleURL {
                NavigationLink { FilesBrowserView(model: FilesModel(startURL: bundle)) } label: {
                    Label("Open bundle", systemImage: "app.badge")
                }
            }
        }
        .glassCard()
    }

    private func pathRow(_ label: String, _ url: URL?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(accent)
            if let url {
                Text(url.path).font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(AppTheme.secondaryText).textSelection(.enabled)
                Button {
                    UIPasteboard.general.string = url.path
                } label: { Label("Copy path", systemImage: "doc.on.doc") }.font(.caption)
            } else {
                Text("Not reachable on this profile").font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    private var actionsCard: some View {
        VStack(spacing: 10) {
            actionButton("Open", "apps.iphone", enabled: entry.id == Bundle.main.bundleIdentifier) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            actionButton("Clear cache", "trash.circle", enabled: entry.dataURL != nil) {
                do { try service.clearCache(entry); message = "Cache cleared."; Haptics.success() }
                catch { message = error.localizedDescription; Haptics.error() }
            }
            actionButton("Clear data", "minus.circle.dashed", enabled: priv.fullyRooted) {
                do { try service.clearData(entry); message = "Data cleared."; Haptics.success() }
                catch { message = error.localizedDescription; Haptics.error() }
            }
            actionButton("Back up data", "externaldrive.badge.plus", enabled: entry.dataURL != nil) {
                do { let dest = try service.backup(entry); message = "Backed up to \(dest.lastPathComponent)." }
                catch { message = error.localizedDescription }
            }
            actionButton("Restore latest backup", "arrow.uturn.backward.circle", enabled: priv.fullyRooted) {
                if let latest = service.backups(for: entry).first {
                    do { try service.restore(latest: latest, into: entry); message = "Restored." }
                    catch { message = error.localizedDescription }
                } else { message = "No backup found." }
            }
            actionButton("Uninstall", "trash", enabled: priv.fullyRooted, destructive: true) {
                do { try service.uninstall(entry); service.load(); dismiss() }
                catch { message = error.localizedDescription }
            }
            if !priv.fullyRooted {
                Text("Clear data, uninstall and restore require a jailbreak. Cache clear and backup work through hotd0g when the container is reachable; close the app first.")
                    .font(.caption).foregroundStyle(AppTheme.secondaryText)
            }
        }
        .glassCard()
    }

    private func actionButton(_ title: String, _ icon: String, enabled: Bool = true,
                              destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).frame(maxWidth: .infinity).padding(8)
        }
        .buttonStyle(.bordered)
        .tint(destructive ? AppTheme.destructive : accent)
        .disabled(!enabled)
    }
}
