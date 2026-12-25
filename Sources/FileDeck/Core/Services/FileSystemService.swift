import Foundation
import UIKit

/// Real filesystem operations. All paths are handled through FileManager;
/// privileged mutations (chown, system paths) are dispatched via RootCommandRunner.
final class FileSystemService {
    static let shared = FileSystemService()
    private let fm = FileManager.default

    enum FSError: LocalizedError {
        case unreachable(String), createFailed(String), renameFailed(String),
             moveFailed(String), copyFailed(String), deleteFailed(String),
             permissionFailed(String)
        var errorDescription: String? {
            switch self {
            case .unreachable(let p): return "Cannot read \(p)"
            case .createFailed(let p): return "Could not create \(p)"
            case .renameFailed(let p): return "Could not rename \(p)"
            case .moveFailed(let p): return "Could not move \(p)"
            case .copyFailed(let p): return "Could not copy \(p)"
            case .deleteFailed(let p): return "Could not delete \(p)"
            case .permissionFailed(let p): return "Permission change failed for \(p)"
            }
        }
    }

    // MARK: Standard locations

    struct LocationItem: Identifiable {
        let id: URL
        let name: String
        let system: Bool
    }

    var documentsURL: URL { fm.urls(for: .documentDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory }
    var tmpURL: URL { fm.temporaryDirectory }
    var cachesURL: URL { fm.urls(for: .cachesDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory }
    var inboxURL: URL { documentsURL.appendingPathComponent("Inbox", isDirectory: true) }
    var iCloudDocumentsURL: URL? {
        FileManager.default.url(forUbiquityContainerIdentifier: nil)?
            .appendingPathComponent("Documents", isDirectory: true)
    }

    /// Resolve a typed start path ("Documents", "Tmp", "Caches", "Inbox", "iCloud")
    /// or an absolute filesystem path.
    func resolve(path: String) -> URL? {
        switch path {
        case "Documents": return documentsURL
        case "Tmp", "tmp": return tmpURL
        case "Caches": return cachesURL
        case "Inbox": return inboxURL
        case "iCloud": return iCloudDocumentsURL
        case "Containers", "App Data":
            return URL(fileURLWithPath: "/private/var/mobile/Containers/Data/Application")
        case "Media":
            return URL(fileURLWithPath: "/private/var/mobile/Media")
        default:
            let canonical = HotdogAccessManager.canonical(path)
            let url = URL(fileURLWithPath: canonical)
            if fm.fileExists(atPath: url.path) { return url }
            // hotd0g paths may not stat until granted; let reload() grant+list.
            return HotdogAccessManager.shared.supports(canonical) ? url : nil
        }
    }

    func standardLocations(showHidden: Bool) -> [LocationItem] {
        var out: [LocationItem] = [
            LocationItem(id: documentsURL, name: "Documents", system: true),
            LocationItem(id: tmpURL, name: "Tmp", system: true),
            LocationItem(id: cachesURL, name: "Caches", system: true),
            LocationItem(id: inboxURL, name: "Inbox", system: true)
        ]
        out += [
            LocationItem(id: URL(fileURLWithPath: "/private/var/mobile/Containers/Data/Application"), name: "App Data (hotd0g)", system: true),
            LocationItem(id: URL(fileURLWithPath: "/private/var/mobile/Containers/Shared/AppGroup"), name: "App Groups (hotd0g)", system: true),
            LocationItem(id: URL(fileURLWithPath: "/private/var/mobile/Media"), name: "Media (hotd0g)", system: true)
        ]
        if let iCloud = iCloudDocumentsURL {
            out.append(LocationItem(id: iCloud, name: "iCloud Drive", system: true))
        }
        return out
    }

    // MARK: Listing

    func items(at url: URL, showHidden: Bool, sort: SortOption) throws -> [FileItem] {
        let keys: [URLResourceKey] = [
            .nameKey, .isDirectoryKey, .isSymbolicLinkKey,
            .fileSizeKey, .contentModificationDateKey
        ]
        let dir = HotdogAccessManager.canonicalURL(url)
        _ = HotdogAccessManager.shared.grant(url: dir)
        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys,
                                              options: showHidden ? [] : [.skipsHiddenFiles])
        } catch {
            // Fall back to hotd0g's own listing (grants the folder itself).
            guard let names = HotdogAccessManager.shared.listDirectory(path: dir.path) else {
                throw FSError.unreachable(dir.path + " — " + HotdogAccessManager.shared.status)
            }
            urls = names.filter { showHidden || !$0.hasPrefix(".") }
                        .map { dir.appendingPathComponent($0) }
        }
        // Skip entries that vanish / refuse stat instead of failing the folder.
        let items = urls.compactMap { try? makeItem(for: $0) }
        return sorted(items, by: sort)
    }

    func makeItem(for rawURL: URL) throws -> FileItem {
        let url = HotdogAccessManager.canonicalURL(rawURL)
        _ = HotdogAccessManager.shared.grant(path: url.deletingLastPathComponent().path)
        let attrs = try fm.attributesOfItem(atPath: url.path)
        let name = url.lastPathComponent
        let isDir = (attrs[.type] as? FileAttributeType) == .typeDirectory
        let mode = attrs[.posixPermissions] as? Int
        let size = attrs[.size] as? Int64
        let date = attrs[.modificationDate] as? Date
        let owner = attrs[.ownerAccountName] as? String
        let group = attrs[.groupOwnerAccountName] as? String
        var symlinkTarget: String?
        var isLink = false
        if let t = try? fm.destinationOfSymbolicLink(atPath: url.path) {
            isLink = true; symlinkTarget = t
        }
        return FileItem(
            url: url, name: name, isDirectory: isDir, isSymbolicLink: isLink,
            size: size, modificationDate: date, posixPermissions: mode,
            ownerName: owner, groupName: group, symlinkTarget: symlinkTarget,
            type: FileType(url: url)
        )
    }

    func sorted(_ items: [FileItem], by sort: SortOption) -> [FileItem] {
        items.sorted(by: { (lhs: FileItem, rhs: FileItem) -> Bool in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory && !rhs.isDirectory }
            switch sort {
            case .name: return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .date: return (lhs.modificationDate ?? .distantPast) > (rhs.modificationDate ?? .distantPast)
            case .size: return (lhs.size ?? 0) > (rhs.size ?? 0)
            case .type: return lhs.name.pathExtension.lowercased() < rhs.name.pathExtension.lowercased()
            }
        })
    }

    func search(in url: URL, query: String, showHidden: Bool) throws -> [FileItem] {
        guard !query.isEmpty else { return try items(at: url, showHidden: showHidden, sort: .name) }
        let all = try items(at: url, showHidden: showHidden, sort: .name)
        return all.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    // MARK: Mutating operations

    func createFolder(at parent: URL, name: String) throws {
        let url = parent.appendingPathComponent(name, isDirectory: true)
        HotdogAccessManager.shared.grantForMutation(url: url)
        do { try fm.createDirectory(at: url, withIntermediateDirectories: true) }
        catch { throw FSError.createFailed(url.path) }
    }

    func createEmptyFile(at parent: URL, name: String) throws {
        let url = parent.appendingPathComponent(name)
        HotdogAccessManager.shared.grantForMutation(url: url)
        guard !fm.fileExists(atPath: url.path) else { throw FSError.createFailed(name) }
        guard fm.createFile(atPath: url.path, contents: nil) else { throw FSError.createFailed(url.path) }
    }

    func rename(_ item: FileItem, newName: String) throws {
        let dest = item.url.deletingLastPathComponent().appendingPathComponent(newName)
        HotdogAccessManager.shared.grantForMutation(url: item.url)
        do { try fm.moveItem(at: item.url, to: dest) }
        catch { throw FSError.renameFailed(newName) }
    }

    func copy(_ items: [FileItem], to destination: URL) throws {
        for item in items {
            let dest = destination.appendingPathComponent(item.name)
            HotdogAccessManager.shared.grantForMutation(url: item.url)
            HotdogAccessManager.shared.grantForMutation(url: dest)
            do { try fm.copyItem(at: item.url, to: dest) }
            catch { throw FSError.copyFailed(item.name) }
        }
    }

    func move(_ items: [FileItem], to destination: URL) throws {
        for item in items {
            let dest = destination.appendingPathComponent(item.name)
            HotdogAccessManager.shared.grantForMutation(url: item.url)
            HotdogAccessManager.shared.grantForMutation(url: dest)
            do { try fm.moveItem(at: item.url, to: dest) }
            catch { throw FSError.moveFailed(item.name) }
        }
    }

    func delete(_ items: [FileItem], trashInstead: Bool = true) throws {
        for item in items {
            HotdogAccessManager.shared.grantForMutation(url: item.url)
            do {
                // Trash only works inside our container; other apps' containers
                // (hotd0g) delete directly.
                let inOwn = item.url.path.hasPrefix(documentsURL.deletingLastPathComponent().path)
                if trashInstead, inOwn {
                    try fm.trashItem(at: item.url, resultingItemURL: nil)
                } else {
                    try fm.removeItem(at: item.url)
                }
            } catch { throw FSError.deleteFailed(item.name + " — " + error.localizedDescription) }
        }
    }

    func setPosixPermissions(_ mode: Int, for item: FileItem) throws {
        HotdogAccessManager.shared.grantForMutation(url: item.url)
        do {
            try fm.setAttributes([.posixPermissions: mode], ofItemAtPath: item.url.path)
        } catch { throw FSError.permissionFailed(item.name) }
    }

    // MARK: Capacity

    func freeBytes() -> Int64 {
        do {
            let vals = try documentsURL.resourceValues(forKeys: [.volumeAvailableCapacityKey])
            return Int64(vals.volumeAvailableCapacity ?? 0)
        } catch { return 0 }
    }

    func totalCapacityBytes() -> Int64 {
        do {
            let vals = try documentsURL.resourceValues(forKeys: [.volumeTotalCapacityKey])
            return Int64(vals.volumeTotalCapacity ?? 0)
        } catch { return 0 }
    }
}
