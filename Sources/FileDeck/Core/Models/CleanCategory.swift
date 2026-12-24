import Foundation

struct CleanCategory: Identifiable {
    let id: String
    let title: String
    let detail: String
    let rootedOnly: Bool
    var enabled: Bool = true
    var size: Int64 = 0
    var fileCount: Int = 0
    var locations: [URL]
}
