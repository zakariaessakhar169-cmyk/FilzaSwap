import Foundation

struct AppEntry: Identifiable, Hashable {
    let id: String                 // bundle identifier
    let name: String
    let version: String
    let size: Int64?
    let isSystem: Bool
    let bundleURL: URL?
    let dataURL: URL?
    let groupURLs: [URL]
    let iconData: Data?

    static func == (lhs: AppEntry, rhs: AppEntry) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
