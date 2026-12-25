import SwiftUI
import Combine

/// Persisted user preferences: appearance, browser defaults, WebDAV settings.
final class PreferencesStore: ObservableObject {
    static let shared = PreferencesStore()

    private let defaults = UserDefaults.standard
    private enum Key {
        static let accent = "pref.accent"
        static let showHidden = "pref.showHidden"
        static let startPath = "pref.startPath"
        static let defaultView = "pref.defaultView"
        static let webdavEnabled = "pref.webdav.enabled"
        static let webdavUseAuth = "pref.webdav.useAuth"
        static let webdavUser = "pref.webdav.user"
        static let webdavPass = "pref.webdav.pass"
        static let webdavPort = "pref.webdav.port"
        static let webdavRoot = "pref.webdav.root"
        static let favSort = "pref.sort"
    }

    @Published var accent: AccentColor {
        didSet { defaults.set(accent.rawValue, forKey: Key.accent) }
    }
    @Published var showHidden: Bool {
        didSet { defaults.set(showHidden, forKey: Key.showHidden) }
    }
    /// Path label ("Documents", "tmp", or absolute path).
    @Published var startPath: String {
        didSet { defaults.set(startPath, forKey: Key.startPath) }
    }
    @Published var defaultView: BrowserViewMode {
        didSet { defaults.set(defaultView.rawValue, forKey: Key.defaultView) }
    }
    @Published var webdavEnabled: Bool {
        didSet { defaults.set(webdavEnabled, forKey: Key.webdavEnabled) }
    }
    @Published var webdavUseAuth: Bool {
        didSet { defaults.set(webdavUseAuth, forKey: Key.webdavUseAuth) }
    }
    @Published var webdavUser: String {
        didSet { defaults.set(webdavUser, forKey: Key.webdavUser) }
    }
    @Published var webdavPass: String {
        didSet { defaults.set(webdavPass, forKey: Key.webdavPass) }
    }
    @Published var webdavPort: Int {
        didSet { defaults.set(webdavPort, forKey: Key.webdavPort) }
    }
    /// Folder served by WebDAV: "Documents", "Tmp", "Caches", or absolute path.
    @Published var webdavRoot: String {
        didSet { defaults.set(webdavRoot, forKey: Key.webdavRoot) }
    }
    @Published var sortOption: SortOption {
        didSet { defaults.set(sortOption.rawValue, forKey: Key.favSort) }
    }

    private init() {
        accent = AccentColor(rawValue: defaults.string(forKey: Key.accent) ?? "") ?? .indigo
        showHidden = defaults.bool(forKey: Key.showHidden)
        startPath = defaults.string(forKey: Key.startPath) ?? "Documents"
        defaultView = BrowserViewMode(rawValue: defaults.string(forKey: Key.defaultView) ?? "") ?? .list
        webdavEnabled = defaults.bool(forKey: Key.webdavEnabled)
        webdavUseAuth = defaults.bool(forKey: Key.webdavUseAuth)
        webdavUser = defaults.string(forKey: Key.webdavUser) ?? "user"
        webdavPass = defaults.string(forKey: Key.webdavPass) ?? ""
        let storedPort = defaults.integer(forKey: Key.webdavPort)
        webdavPort = (1024...65535).contains(storedPort) ? storedPort : 11111
        webdavRoot = defaults.string(forKey: Key.webdavRoot) ?? "Documents"
        sortOption = SortOption(rawValue: defaults.string(forKey: Key.favSort) ?? "") ?? .name
    }
}

enum AccentColor: String, CaseIterable, Identifiable {
    case indigo, teal, mint, orange, rose, lime, violet
    var id: RawValue { rawValue }
    var label: String { rawValue.capitalized }
    var color: Color {
        switch self {
        case .indigo: return .indigo
        case .teal:   return .teal
        case .mint:   return .mint
        case .orange: return .orange
        case .rose:   return .pink
        case .lime:   return .green
        case .violet: return .purple
        }
    }
}

enum BrowserViewMode: String, CaseIterable, Identifiable {
    case list, grid
    var id: RawValue { rawValue }
    var icon: String { self == .list ? "list.bullet" : "square.grid.2x2" }
}

enum SortOption: String, CaseIterable, Identifiable {
    case name, date, size, type
    var id: RawValue { rawValue }
    var label: String {
        switch self {
        case .name: return "Name"; case .date: return "Date"
        case .size: return "Size"; case .type: return "Type"
        }
    }
    var icon: String {
        switch self {
        case .name: return "textformat.abc"; case .date: return "calendar"
        case .size: return "internaldrive"; case .type: return "questionmark.square"
        }
    }
}
