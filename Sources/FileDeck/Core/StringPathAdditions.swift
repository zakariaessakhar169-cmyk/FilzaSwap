import Foundation

/// NSString-style path helpers used across the UI.
extension String {
    var pathExtension: String { (self as NSString).pathExtension }
    var deletingPathExtension: String { (self as NSString).deletingPathExtension }
}
