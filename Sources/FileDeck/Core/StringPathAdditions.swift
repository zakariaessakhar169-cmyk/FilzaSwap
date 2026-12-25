import Foundation

/// NSString-style path helpers used across the UI (String has no such members).
extension String {
    var pathExtension: String { (self as NSString).pathExtension }
    var deletingPathExtension: String { (self as NSString).deletingPathExtension }
    func deletingPathExtension() -> String { (self as NSString).deletingPathExtension }
}
