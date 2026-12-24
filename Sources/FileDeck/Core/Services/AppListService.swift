import Foundation
import UIKit

/// Installed-app enumeration and container actions.
/// Stock build returns only FileDeck itself; broader profiles read the system
/// container directories when entitlements permit.
final class AppListService: ObservableObject {
    static let shared = AppListService()
    @Published var entries: [AppEntry] = []
    @Published var message: String?
    private let fm = FileManager.default

    @Published var loading = false

    /// Async: hotd0g token requests and container scans can take seconds and
    /// must never block the main thread (watchdog/startup-crash risk).
    func load() {
        guard !loading else { return }
        loading = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var out = [self.ownEntry()]
            let scanned = self.scanContainers()
            out.append(contentsOf: scanned.filter { $0.id != Bundle.main.bundleIdentifier })
            let msg: String? = scanned.isEmpty
                ? "No other app containers visible yet. \(HotdogAccessManager.shared.status) On iOS 18 pick a carrier folder in Settings → hotd0g access, then Test access."
                : nil
            if !scanned.isEmpty { PrivilegeManager.shared.markHotdogActive() }
            DispatchQueue.main.async {
                self.entries = out
                self.message = msg
                self.loading = false
            }
        }
    }

    // MARK: Enumeration

    private func ownEntry() -> AppEntry {
        let info = Bundle.main.infoDictionary ?? [:]
        let name = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String) ?? "FileDeck"
        let version = info["CFBundleShortVersionString"] as? String ?? "—"
        let id = Bundle.main.bundleIdentifier ?? "com.filedeck.app"
        return AppEntry(
            id: id, name: name, version: version,
            size: 0, isSystem: false,
            bundleURL: Bundle.main.bundleURL,
            dataURL: fm.urls(for: .documentDirectory, in: .userDomainMask).first,
            groupURLs: [], iconData: nil)
    }

    private func metadataID(in container: URL) -> String? {
        _ = HotdogAccessManager.shared.grant(url: container)
        let meta = container.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
        guard let dict = NSDictionary(contentsOf: meta) else { return nil }
        return dict["MCMMetadataIdentifier"] as? String
    }

    private func childDirs(_ root: String) -> [URL] {
        let names = HotdogAccessManager.shared.listDirectory(path: root) ?? []
        return names.map { URL(fileURLWithPath: root).appendingPathComponent($0) }
    }

    /// Data containers are the source of truth on hotd0g (bundle containers
    /// under /private/var/containers may stay refused). Bundle info/icon are
    /// merged in only when readable. No recursive size walk: that hung the
    /// main thread and followed symlink loops in earlier builds.
    private func scanContainers() -> [AppEntry] {
        let dataRoot = "/private/var/mobile/Containers/Data/Application"
        let bundleRoot = "/private/var/containers/Bundle/Application"
        let groupRoot = "/private/var/mobile/Containers/Shared/AppGroup"

        var bundles: [String: (url: URL, name: String, version: String, icon: Data?)] = [:]
        for uuidDir in childDirs(bundleRoot) {
            _ = HotdogAccessManager.shared.grant(url: uuidDir)
            guard let names = try? fm.contentsOfDirectory(atPath: uuidDir.path),
                  let appName = names.first(where: { $0.hasSuffix(".app") }) else { continue }
            let appURL = uuidDir.appendingPathComponent(appName)
            _ = HotdogAccessManager.shared.grant(url: appURL)
            guard let dict = NSDictionary(contentsOf: appURL.appendingPathComponent("Info.plist")),
                  let id = dict["CFBundleIdentifier"] as? String else { continue }
            bundles[id] = (appURL,
                           (dict["CFBundleDisplayName"] as? String) ?? (dict["CFBundleName"] as? String) ?? id,
                           dict["CFBundleShortVersionString"] as? String ?? "—",
                           iconData(in: appURL))
        }

        var groups: [String: [URL]] = [:]
        for dir in childDirs(groupRoot) {
            _ = HotdogAccessManager.shared.grant(url: dir)
            let meta = dir.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
            guard let dict = NSDictionary(contentsOf: meta),
                  let ids = dict["MCMMetadataIdentifiers"] as? [String] else { continue }
            for id in ids { groups[id, default: []].append(dir) }
        }

        var seen = Set<String>()
        var out: [AppEntry] = []
        for dir in childDirs(dataRoot) {
            guard let id = metadataID(in: dir), !seen.contains(id) else { continue }
            seen.insert(id)
            let b = bundles[id]
            out.append(AppEntry(
                id: id,
                name: b?.name ?? id,
                version: b?.version ?? "—",
                size: 0,
                isSystem: id.hasPrefix("com.apple."),
                bundleURL: b?.url,
                dataURL: dir,
                groupURLs: groups[id] ?? [],
                iconData: b?.icon))
        }
        // Apps whose data container is hidden but bundle readable.
        for (id, b) in bundles where !seen.contains(id) {
            out.append(AppEntry(id: id, name: b.name, version: b.version, size: 0,
                                isSystem: id.hasPrefix("com.apple."), bundleURL: b.url,
                                dataURL: nil, groupURLs: groups[id] ?? [], iconData: b.icon))
        }
        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func iconData(in bundle: URL) -> Data? {
        for name in ["AppIcon60x60@2x.png", "AppIcon60x60@3x.png", "icon.png", "Icon.png"] {
            let url = bundle.appendingPathComponent(name)
            if let data = try? Data(contentsOf: url), data.count < 2_000_000,
               UIImage(data: data) != nil { return data }
        }
        return nil
    }

    // MARK: Actions

    func clearCache(_ entry: AppEntry) throws {
        guard let data = entry.dataURL else { throw AppActionError.unavailable("No data container readable.") }
        let cache = data.appendingPathComponent("Library/Caches")
        if PrivilegeManager.shared.fullyRooted {
            try RootCommandRunner.shared.removeRecursive(path: cache.path)
        } else {
            HotdogAccessManager.shared.grantForMutation(url: cache)
            do {
                if fm.fileExists(atPath: cache.path) { try fm.removeItem(at: cache) }
                try fm.createDirectory(at: cache, withIntermediateDirectories: true)
            } catch {
                throw AppActionError.unavailable("Cache clear refused: \(error.localizedDescription)")
            }
        }
    }

    func clearData(_ entry: AppEntry) throws {
        guard PrivilegeManager.shared.fullyRooted, let data = entry.dataURL else {
            throw AppActionError.unavailable("Data wipe requires a jailbreak; FileDeck never deletes another sandbox container.")
        }
        try RootCommandRunner.shared.removeRecursive(path: data.path)
    }

    func backup(_ entry: AppEntry) throws -> URL {
        guard let data = entry.dataURL else { throw AppActionError.unavailable("No data container readable.") }
        let backups = FileSystemService.shared.documentsURL
            .appendingPathComponent("AppBackups", isDirectory: true)
        try fm.createDirectory(at: backups, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let dest = backups.appendingPathComponent("\(entry.id)-\(stamp)")
        HotdogAccessManager.shared.grantForMutation(url: data)
        do { try fm.copyItem(at: data, to: dest) }
        catch { throw AppActionError.unavailable("Backup refused (app may be running / files locked): \(error.localizedDescription)") }
        return dest
    }

    func backups(for entry: AppEntry) -> [URL] {
        let backups = FileSystemService.shared.documentsURL.appendingPathComponent("AppBackups")
        let urls = (try? fm.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.lastPathComponent.hasPrefix(entry.id) }.sorted(by: { $0.lastPathComponent > $1.lastPathComponent })
    }

    func restore(latest url: URL, into entry: AppEntry) throws {
        guard PrivilegeManager.shared.fullyRooted, let data = entry.dataURL else {
            throw AppActionError.unavailable("Restore requires the root helper.")
        }
        try RootCommandRunner.shared.removeRecursive(path: data.path)
        try fm.copyItem(at: url, to: data)
    }

    func uninstall(_ entry: AppEntry) throws {
        if PrivilegeManager.shared.fullyRooted {
            try RootCommandRunner.shared.removeRecursive(path: entry.bundleURL?.path ?? "/private/var/mobile")
        } else {
            throw AppActionError.unavailable("Uninstalling apps requires TrollStore (its own Apps tab) or a jailbreak.")
        }
    }
}

enum AppActionError: LocalizedError {
    case unavailable(String)
    var errorDescription: String? { if case .unavailable(let m) = self { return m }; return nil }
}
