import Foundation
import SwiftUI

@MainActor
final class FilesModel: ObservableObject {
    @Published var currentURL: URL
    @Published var items: [FileItem] = []
    @Published var query = ""
    @Published var selection: Set<URL> = []
    @Published var multiSelect = false
    @Published var errorMessage: String?
    @Published var pathInput = ""
    @Published var viewer: FileItem?
    @Published var infoItem: FileItem?
    @Published var renameItem: FileItem?
    @Published var importTarget: URL?

    let fs = FileSystemService.shared
    let stores = BookmarkStores.shared
    private let prefs = PreferencesStore.shared

    var displayed: [FileItem] {
        let base = query.isEmpty ? items : items.filter {
            $0.name.localizedCaseInsensitiveContains(query)
        }
        return fs.sorted(base, by: prefs.sortOption)
    }

    var atHome: Bool { currentURL.standardizedFileURL == fs.documentsURL.standardizedFileURL }

    init(startURL: URL? = nil) {
        currentURL = startURL.map(HotdogAccessManager.canonicalURL)
            ?? fs.resolve(path: prefs.startPath) ?? fs.documentsURL
        reload()
    }

    func reload() {
        do {
            let list = try fs.items(at: currentURL, showHidden: prefs.showHidden, sort: prefs.sortOption)
            items = list
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            items = []
        }
    }

    func open(_ item: FileItem) {
        if item.isDirectory {
            currentURL = item.url
            selection.removeAll()
            reload()
        } else {
            stores.addRecent(item.url.path)
            viewer = item
        }
    }

    func goUp() {
        let parent = currentURL.deletingLastPathComponent()
        if parent != currentURL { currentURL = parent; selection.removeAll(); reload() }
    }

    func jump(to path: String) {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = fs.resolve(path: trimmed) else {
            errorMessage = "Path not reachable: \(trimmed). hotd0g covers /private/var/mobile/Containers and /private/var/mobile/Media; /var itself stays refused."
            Haptics.warning()
            return
        }
        currentURL = url
        selection.removeAll()
        reload()
    }

    func toggleFavorite(_ item: FileItem) {
        stores.toggleFavorite(item.url.path)
        Haptics.light()
    }

    func beginRename(_ item: FileItem) { renameItem = item }

    // MARK: Operations

    func copySelected() {
        let paths = selectedItems.map(\.url.path)
        stores.setClipboard(paths, operation: .copy)
        Haptics.medium()
    }

    func cutSelected() {
        let paths = selectedItems.map(\.url.path)
        stores.setClipboard(paths, operation: .cut)
        Haptics.medium()
    }

    func copySelectedSingle(_ item: FileItem) {
        stores.setClipboard([item.url.path], operation: .copy); Haptics.medium()
    }

    func cutSelectedSingle(_ item: FileItem) {
        stores.setClipboard([item.url.path], operation: .cut); Haptics.medium()
    }

    func paste() {
        let entries = stores.clipboard
        guard !entries.isEmpty else { return }
        let urls = entries.compactMap { URL(fileURLWithPath: $0.path) }
        let items = urls.compactMap { try? fs.makeItem(for: $0) }
        do {
            if entries.first?.operation == .copy {
                try fs.copy(items, to: currentURL)
            } else {
                try fs.move(items, to: currentURL)
                stores.clearClipboard()
            }
            Haptics.success()
            reload()
        } catch { errorMessage = error.localizedDescription; Haptics.error() }
    }

    func deleteSelected() {
        do { try fs.delete(selectedItems); selection.removeAll(); Haptics.success(); reload() }
        catch { errorMessage = error.localizedDescription; Haptics.error() }
    }

    func delete(_ item: FileItem) {
        do { try fs.delete([item]); Haptics.success(); reload() }
        catch { errorMessage = error.localizedDescription }
    }

    func rename(_ item: FileItem, newName: String) {
        do { try fs.rename(item, newName: newName); Haptics.success(); reload() }
        catch { errorMessage = error.localizedDescription; Haptics.error() }
    }

    func createFolder(named name: String) {
        do { try fs.createFolder(at: currentURL, name: name); reload(); Haptics.success() }
        catch { errorMessage = error.localizedDescription }
    }

    func createFile(named name: String) {
        do { try fs.createEmptyFile(at: currentURL, name: name); reload(); Haptics.success() }
        catch { errorMessage = error.localizedDescription }
    }

    func zipSelected() {
        let urls = selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        let dest = currentURL.appendingPathComponent("Archive-\(Int(Date().timeIntervalSince1970)).zip")
        do { try ArchiveService.shared.createZip(from: urls, to: dest); reload(); Haptics.success() }
        catch { errorMessage = error.localizedDescription; Haptics.error() }
    }

    func extract(_ item: FileItem) {
        let dest = currentURL.appendingPathComponent(item.name.deletingPathExtension())
        do { try ArchiveService.shared.extract(fileAt: item.url, to: dest); reload(); Haptics.success() }
        catch { errorMessage = error.localizedDescription; Haptics.error() }
    }

    var selectedItems: [FileItem] {
        items.filter { selection.contains($0.url) }
    }

    func favoriteURLs() -> [URL] {
        stores.favorites.compactMap { fs.resolve(path: $0) }
    }

    func recentURLs() -> [FileItem] {
        stores.recents.compactMap { entry in
            let url = URL(fileURLWithPath: entry.path)
            _ = HotdogAccessManager.shared.grant(path: url.deletingLastPathComponent().path)
            guard FileManager.default.fileExists(atPath: entry.path) else { return nil }
            return try? fs.makeItem(for: url)
        }
    }
}
