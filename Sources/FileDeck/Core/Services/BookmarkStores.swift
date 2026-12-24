import Foundation
import Combine

/// Favorites (bookmarks), recently opened files, and in-app clipboard history.
/// Persisted as path strings; absolute paths work on TrollStore/jailbreak,
/// container-relative paths resolve on every profile.

struct RecentEntry: Codable, Identifiable {
    var id: String { path }
    let path: String
    let date: Date
}

struct ClipboardEntry: Codable, Identifiable {
    enum Operation: String, Codable { case copy, cut }
    var id: String { path }
    let path: String
    let operation: Operation
    let date: Date
}

final class BookmarkStores: ObservableObject {
    static let shared = BookmarkStores()
    private let defaults = UserDefaults.standard

    @Published var favorites: [String]
    @Published var recents: [RecentEntry]
    @Published var clipboard: [ClipboardEntry]

    private init() {
        favorites = defaults.stringArray(forKey: "favorites") ?? []
        recents = (try? (defaults.data(forKey: "recents").flatMap {
            try JSONDecoder().decode([RecentEntry].self, from: $0)
        })) ?? []
        clipboard = (try? (defaults.data(forKey: "clipboard").flatMap {
            try JSONDecoder().decode([ClipboardEntry].self, from: $0)
        })) ?? []
    }

    private func persist() {
        defaults.set(favorites, forKey: "favorites")
        if let d = try? JSONEncoder().encode(recents) { defaults.set(d, forKey: "recents") }
        if let d = try? JSONEncoder().encode(clipboard) { defaults.set(d, forKey: "clipboard") }
    }

    func toggleFavorite(_ path: String) {
        if favorites.contains(path) { favorites.removeAll { $0 == path } }
        else { favorites.insert(path, at: 0) }
        persist()
    }

    func isFavorite(_ path: String) -> Bool { favorites.contains(path) }

    func addRecent(_ path: String) {
        recents.removeAll { $0.path == path }
        recents.insert(RecentEntry(path: path, date: Date()), at: 0)
        if recents.count > 60 { recents = Array(recents.prefix(60)) }
        persist()
    }

    func setClipboard(_ paths: [String], operation: ClipboardEntry.Operation) {
        clipboard = paths.map { ClipboardEntry(path: $0, operation: operation, date: Date()) }
        persist()
    }

    func clearClipboard() { clipboard.removeAll(); persist() }

    func removeFavorite(_ path: String) {
        favorites.removeAll { $0 == path }; persist()
    }
}
