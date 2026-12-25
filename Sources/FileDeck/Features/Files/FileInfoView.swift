import SwiftUI

/// File info screen: metadata, POSIX permission editor, owner/group action,
/// favorite, share, delete. chown requires the root profile.
struct FileInfoView: View {
    let item: FileItem
    @ObservedObject var model: FilesModel
    @Environment(\.accent) private var accent
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var priv = PrivilegeManager.shared
    @ObservedObject private var runner = RootCommandRunner.shared

    @State private var read = true
    @State private var write = false
    @State private var exec = false
    @State private var groupRead = true
    @State private var groupWrite = false
    @State private var groupExec = false
    @State private var otherRead = true
    @State private var otherWrite = false
    @State private var otherExec = false
    @State private var ownerText = "mobile"
    @State private var groupText = "mobile"
    @State private var message: String?
    @State private var share = false

    init(item: FileItem, model: FilesModel) {
        self.item = item
        self.model = model
    }

    private var mode: Int {
        var m = 0
        m += read ? 0o400 : 0; m += write ? 0o200 : 0; m += exec ? 0o100 : 0
        m += groupRead ? 0o040 : 0; m += groupWrite ? 0o020 : 0; m += groupExec ? 0o010 : 0
        m += otherRead ? 0o004 : 0; m += otherWrite ? 0o002 : 0; m += otherExec ? 0o001 : 0
        return m
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    headerCard
                    metadataCard
                    permissionsCard
                    ownerCard
                    actionsCard
                }
                .padding()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Info")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { hydrate() }
        }
    }

    private var headerCard: some View {
        HStack(spacing: 14) {
            FileTypeIcon(type: item.type, name: item.name, size: 56)
            VStack(alignment: .leading) {
                Text(item.name).font(.headline).lineLimit(2)
                Text(item.url.path).font(.caption).foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(3).textSelection(.enabled)
            }
            Spacer()
        }
        .glassCard()
    }

    private var metadataCard: some View {
        VStack(spacing: 8) {
            row("Size", FileItem.byteCount(item.size))
            row("Modified", Formatters.date(item.modificationDate))
            row("Type", String(describing: item.type))
            row("Permissions", item.permissionDisplay)
            row("Owner", item.ownerName ?? "—")
            row("Group", item.groupName ?? "—")
            if let target = item.symlinkTarget { row("Symlink →", target) }
        }
        .glassCard()
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(AppTheme.secondaryText)
            Spacer()
            Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .font(.callout)
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Permissions (chmod)").font(.headline)
            permRow("Owner", $read, $write, $exec)
            permRow("Group", $groupRead, $groupWrite, $groupExec)
            permRow("Other", $otherRead, $otherWrite, $otherExec)
            Text("New mode: \(String(mode, radix: 8))  \(FileItem.modeString(mode))")
                .font(.caption.monospaced()).foregroundStyle(AppTheme.secondaryText)
            Button("Apply chmod \(String(mode, radix: 8))") { applyChmod() }
                .buttonStyle(.borderedProminent).tint(accent)
            if let message { Text(message).font(.caption).foregroundStyle(AppTheme.destructive) }
        }
        .glassCard()
    }

    private func permRow(_ label: String, _ r: Binding<Bool>, _ w: Binding<Bool>, _ x: Binding<Bool>) -> some View {
        HStack {
            Text(label).frame(width: 56, alignment: .leading)
            Toggle("r", isOn: r).toggleStyle(.button).font(.caption)
            Toggle("w", isOn: w).toggleStyle(.button).font(.caption)
            Toggle("x", isOn: x).toggleStyle(.button).font(.caption)
            Spacer()
        }
    }

    private var ownerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Owner / Group (chown)").font(.headline)
            TextField("Owner", text: $ownerText).textFieldStyle(.roundedBorder)
            TextField("Group", text: $groupText).textFieldStyle(.roundedBorder)
            if priv.fullyRooted {
                Button("Apply chown") { applyChown() }.buttonStyle(.borderedProminent).tint(accent)
            } else {
                Text("chown requires a rooted (jailbreak) profile; on stock/TrollStore non-root builds this button stays inactive.")
                    .font(.caption).foregroundStyle(AppTheme.secondaryText)
            }
        }
        .glassCard()
    }

    private var actionsCard: some View {
        VStack(spacing: 10) {
            Button { model.toggleFavorite(item); dismiss() } label: {
                Label(model.stores.isFavorite(item.url.path) ? "Remove favorite" : "Add favorite",
                      systemImage: "star")
            }.frame(maxWidth: .infinity)
            Button { share = true } label: {
                Label("Share / Open-In", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
            }
            .sheet(isPresented: $share) { ShareSheet(urls: [item.url]) }
            if item.type == .zip || item.type == .tar || item.type == .gzip {
                Button { model.extract(item); dismiss() } label: {
                    Label("Extract archive", systemImage: "arrow.down.circle").frame(maxWidth: .infinity)
                }
            }
            Button(role: .destructive) { model.delete(item); dismiss() } label: {
                Label("Delete", systemImage: "trash").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .tint(accent)
        .glassCard()
    }

    private func hydrate() {
        let m = item.posixPermissions ?? 0o644
        read = (m & 0o400) != 0; write = (m & 0o200) != 0; exec = (m & 0o100) != 0
        groupRead = (m & 0o040) != 0; groupWrite = (m & 0o020) != 0; groupExec = (m & 0o010) != 0
        otherRead = (m & 0o004) != 0; otherWrite = (m & 0o002) != 0; otherExec = (m & 0o001) != 0
        ownerText = item.ownerName ?? "mobile"
        groupText = item.groupName ?? "mobile"
    }

    private func applyChmod() {
        do {
            try FileSystemService.shared.setPosixPermissions(mode, for: item)
            message = "Permissions applied."; Haptics.success()
        } catch {
            message = error.localizedDescription; Haptics.error()
        }
    }

    private func applyChown() {
        do {
            try runner.chown(path: item.url.path, owner: ownerText, group: groupText)
            message = "Owner/group applied."; Haptics.success()
        } catch { message = error.localizedDescription; Haptics.error() }
    }
}
