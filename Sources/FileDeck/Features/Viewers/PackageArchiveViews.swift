import SwiftUI
import UIKit

/// Archive preview: real extraction for ZIP / TAR; GZ routed to the helper;
/// RAR reported honestly as unsupported (proprietary unrar needed).
struct ArchiveView: View {
    let item: FileItem
    @Environment(\.accent) private var accent
    @State private var message: String?
    @State private var sharing = false

    private var destination: URL {
        item.url.deletingLastPathComponent()
            .appendingPathComponent(item.name.deletingPathExtension())
    }

    private var formatNote: String {
        switch item.type {
        case .zip:  return "ZIP archive — extracted in-app with ZIPFoundation."
        case .tar:  return "UStar TAR archive — extracted in-app."
        case .gzip: return "GZIP — extracted via the root helper (TrollStore/jailbreak)."
        case .rar:  return "RAR is proprietary; extraction needs a bundled unrar inside the root helper. Not available on stock iOS."
        default:    return "Archive format."
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            FileTypeIcon(type: item.type, name: item.name, size: 64)
            Text(item.name).font(.headline).multilineTextAlignment(.center)
            Text(formatNote).font(.caption).foregroundStyle(AppTheme.secondaryText)
            Button { extract() } label: { Label("Extract here", systemImage: "arrow.down.circle") }
                .buttonStyle(.borderedProminent).tint(accent)
                .disabled(item.type == .rar)
            Button { sharing = true } label: { Label("Share archive", systemImage: "square.and.arrow.up") }
                .buttonStyle(.bordered)
            if let message {
                Text(message).font(.caption).foregroundStyle(AppTheme.destructive).multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding()
        .sheet(isPresented: $sharing) { ShareSheet(urls: [item.url]) }
    }

    private func extract() {
        do {
            try ArchiveService.shared.extract(fileAt: item.url, to: destination)
            message = "Extracted to “\(destination.lastPathComponent)”."
            Haptics.success()
        } catch {
            message = error.localizedDescription
            Haptics.error()
        }
    }
}

/// Package actions for `.ipa`, `.tipa`, `.deb`.
/// Stock iOS cannot install any of these; actions are gated by privilege tier.
struct PackageView: View {
    let item: FileItem
    @Environment(\.accent) private var accent
    @ObservedObject private var priv = PrivilegeManager.shared
    @ObservedObject private var runner = RootCommandRunner.shared
    @State private var message: String?
    @State private var sharing = false

    private var isDeb: Bool { item.type == .deb }
    private var isApplePackage: Bool { item.type == .ipa || item.type == .tipa }

    var body: some View {
        VStack(spacing: 14) {
            FileTypeIcon(type: item.type, name: item.name, size: 64)
            Text(item.name).font(.headline).multilineTextAlignment(.center)
            Text(priv.limitationNote).font(.caption).foregroundStyle(AppTheme.secondaryText)

            if isApplePackage {
                Button { sharing = true } label: {
                    Label("Share → open in TrollStore", systemImage: "square.and.arrow.up")
                }.buttonStyle(.borderedProminent).tint(accent)
                Button { inspectPayload() } label: {
                    Label("Inspect payload (unzip)", systemImage: "shippingbox")
                }.buttonStyle(.bordered)
                if priv.broadAccess {
                    Text("Tip: unsigned IPAs still need AppSync on a jailbroken device.").font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            if isDeb {
                Button { installDeb() } label: {
                    Label("Install via dpkg", systemImage: "arrow.down.circle.fill")
                }
                .buttonStyle(.borderedProminent).tint(accent)
                .disabled(!priv.fullyRooted)
                if !priv.fullyRooted {
                    Text(".deb installation requires a jailbreak (dpkg/apt).").font(.caption)
                        .foregroundStyle(AppTheme.destructive)
                }
            }
            if let message { Text(message).font(.caption).foregroundStyle(AppTheme.destructive) }
            Spacer()
        }
        .padding()
        .sheet(isPresented: $sharing) { ShareSheet(urls: [item.url]) }
    }

    private func inspectPayload() {
        let dest = item.url.deletingLastPathComponent()
            .appendingPathComponent("Payload-" + item.name.deletingPathExtension())
        do {
            try ArchiveService.shared.extract(fileAt: item.url, to: dest)
            message = "Payload extracted to “\(dest.lastPathComponent)”."
            Haptics.success()
        } catch { message = error.localizedDescription }
    }

    private func installDeb() {
        do {
            try runner.dpkgInstall(path: item.url.path)
            message = "dpkg install requested; respring may be required."
            Haptics.success()
        } catch { message = error.localizedDescription; Haptics.error() }
    }
}
