import Foundation
import Combine

/// Real junk scanner/cleaner. Stock profile scans reachable app directories;
/// root-only system categories are built but skipped unless fully rooted.
@MainActor
final class CleanerScanner: ObservableObject {
    static let shared = CleanerScanner()
    @Published var categories: [CleanCategory] = []
    @Published var scanning = false
    @Published var cleaning = false
    @Published var beforeFree: Int64 = 0
    @Published var afterFree: Int64 = 0
    @Published var message: String?

    private let fm = FileManager.default
    private let fs = FileSystemService.shared

    var totalJunk: Int64 {
        categories.filter(\.enabled).reduce(0) { $0 + $1.size }
    }

    var freedBytes: Int64 { max(0, afterFree - beforeFree) }

    func build() -> [CleanCategory] {
        var cats: [CleanCategory] = [
            CleanCategory(id: "caches", title: "App caches",
                          detail: "Library/Caches inside this app", rootedOnly: false,
                          locations: [fs.cachesURL]),
            CleanCategory(id: "tmp", title: "Temporary files",
                          detail: "App temporary directory", rootedOnly: false,
                          locations: [fs.tmpURL]),
            CleanCategory(id: "urlcache", title: "Network URL cache",
                          detail: "URLCache disk usage", rootedOnly: false, locations: []),
            CleanCategory(id: "imports", title: "Stale imports",
                          detail: "Imported files older than 7 days", rootedOnly: false,
                          locations: [fs.documentsURL.appendingPathComponent("Imports")])
        ]
        if PrivilegeManager.shared.containerAccess {
            cats.append(contentsOf: [
                CleanCategory(id: "otherapps", title: "Other app caches",
                              detail: "Third-party data containers’ Library/Caches (hotd0g)",
                              rootedOnly: false, locations: []),
                CleanCategory(id: "system", title: "System caches & logs",
                              detail: "/var/log and system cache directories",
                              rootedOnly: true, locations: []),
                CleanCategory(id: "apt", title: "APT archives",
                              detail: "Downloaded dpkg packages (/var/cache/apt/archives)",
                              rootedOnly: true, locations: [])
            ])
        }
        return cats
    }

    func scan() async {
        scanning = true
        defer { scanning = false }
        message = nil
        beforeFree = fs.freeBytes()
        var cats = build()
        for index in cats.indices {
            if cats[index].rootedOnly && !PrivilegeManager.shared.fullyRooted { continue }
            switch cats[index].id {
            case "urlcache":
                cats[index].size = Int64(URLCache.shared.currentDiskUsage)
                cats[index].fileCount = 1
            case "imports":
                let (size, count) = measure(cats[index].locations, olderThanDays: 7)
                cats[index].size = size; cats[index].fileCount = count
            default:
                var size: Int64 = 0; var count = 0
                for url in cats[index].locations {
                    let (s, c) = measure([url], olderThanDays: nil)
                    size += s; count += c
                }
                cats[index].size = size; cats[index].fileCount = count
            }
        }
        categories = cats
    }

    private func measure(_ urls: [URL], olderThanDays days: Int?) -> (size: Int64, count: Int) {
        var size: Int64 = 0; var count = 0
        let cutoff = Date().addingTimeInterval(-Double(days ?? 0) * 86_400)
        for root in urls {
            guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                                                  options: [.skipsHiddenFiles]) else { continue }
            for case let url as URL in enumerator {
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) else { continue }
                if let days, let date = values.contentModificationDate, date > cutoff { continue }
                size += Int64(values.fileSize ?? 0)
                count += 1
            }
        }
        return (size, count)
    }

    func clean() async {
        cleaning = true
        defer { cleaning = false }
        for index in categories.indices where categories[index].enabled && categories[index].size > 0 {
            let cat = categories[index]
            switch cat.id {
            case "urlcache":
                URLCache.shared.removeAllCachedResponses()
            case "imports":
                deleteChildren(cat.locations, olderThanDays: 7)
            case "otherapps":
                cleanOtherAppCaches()
            case "system":
                cleanSystemPaths()
            case "apt":
                cleanAptArchives()
            default:
                deleteChildren(cat.locations, olderThanDays: nil)
            }
        }
        afterFree = fs.freeBytes()
        await scan()
        message = "Cleanup finished. Storage freed: \(FileItem.byteCount(freedBytes))."
        Haptics.success()
    }

    private func deleteChildren(_ urls: [URL], olderThanDays days: Int?) {
        let cutoff = Date().addingTimeInterval(-Double(days ?? 0) * 86_400)
        for root in urls {
            HotdogAccessManager.shared.grantForMutation(url: root)
            guard let children = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.contentModificationDateKey]) else { continue }
            for child in children {
                if let days, let values = try? child.resourceValues(forKeys: [.contentModificationDateKey]),
                   let date = values.contentModificationDate, date > cutoff { continue }
                try? fm.removeItem(at: child)
            }
        }
    }

    private func cleanOtherAppCaches() {
        let root = "/private/var/mobile/Containers/Data/Application"
        for dir in HotdogAccessManager.shared.listDirectory(path: root) ?? [] {
            let cache = URL(fileURLWithPath: root).appendingPathComponent(dir)
                .appendingPathComponent("Library/Caches")
            HotdogAccessManager.shared.grantForMutation(url: cache)
            if PrivilegeManager.shared.fullyRooted {
                try? RootCommandRunner.shared.removeRecursive(path: cache.path)
            } else if let children = try? fm.contentsOfDirectory(at: cache, includingPropertiesForKeys: nil) {
                children.forEach { try? fm.removeItem(at: $0) }
            }
        }
    }

    private func cleanSystemPaths() {
        let paths = PrivilegeManager.shared.tier == .rooted
            ? ["/private/var/log", "/private/var/mobile/Library/Caches"]
            : []
        for path in paths { try? RootCommandRunner.shared.removeRecursive(path: path) }
    }

    private func cleanAptArchives() {
        let rootless = FileManager.default.fileExists(atPath: "/var/jb")
        let path = (rootless ? "/var/jb" : "") + "/var/cache/apt/archives"
        try? RootCommandRunner.shared.removeRecursive(path: path)
    }
}
