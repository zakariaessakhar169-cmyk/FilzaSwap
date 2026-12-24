import Foundation
import UIKit

/// Classification used by the custom icon set and viewer routing.
enum FileType {
    case folder, symlink
    case text, json, plist, sqlite
    case image, audio, video, pdf
    case zip, gzip, tar, rar
    case deb, ipa, tipa, executable
    case other

    init(url: URL) {
        if let vals = try? url.resourceValues(forKeys: [.isSymbolicLinkKey]), vals.isSymbolicLink == true {
            self = .symlink; return
        }
        if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
            self = .folder; return
        }
        switch url.pathExtension.lowercased() {
        case "txt","md","csv","log","sh","conf","ini","env","rtf": self = .text
        case "json": self = .json
        case "plist": self = .plist
        case "sqlite","sqlite3","db","sqlitedb": self = .sqlite
        case "png","jpg","jpeg","gif","webp","heic","heif","svg","tif","bmp","ico": self = .image
        case "mp3","m4a","aac","wav","flac","ogg","wma": self = .audio
        case "mp4","mov","m4v","avi","mkv","webm","3gp": self = .video
        case "pdf": self = .pdf
        case "zip": self = .zip
        case "gz","gzip","tgz": self = .gzip
        case "tar": self = .tar
        case "rar": self = .rar
        case "deb": self = .deb
        case "ipa": self = .ipa
        case "tipa": self = .tipa
        case "macho","app","dylib","framework","bin","sh": self = .executable
        default: self = .other
        }
    }
}

struct FileItem: Identifiable, Hashable {
    let url: URL
    let name: String
    let isDirectory: Bool
    let isSymbolicLink: Bool
    let size: Int64?
    let modificationDate: Date?
    let posixPermissions: Int?          // octal mode bits, e.g. 0o755
    let ownerName: String?
    let groupName: String?
    let symlinkTarget: String?
    let type: FileType

    var id: URL { url }

    var permissionDisplay: String {
        guard let mode = posixPermissions else { return "—" }
        return FileItem.modeString(mode)
    }

    static func modeString(_ mode: Int) -> String {
        let r = (mode & 0o400) != 0 ? "r" : "-"
        let w = (mode & 0o200) != 0 ? "w" : "-"
        let x = (mode & 0o100) != 0 ? "x" : "-"
        let gr = (mode & 0o040) != 0 ? "r" : "-"
        let gw = (mode & 0o020) != 0 ? "w" : "-"
        let gx = (mode & 0o010) != 0 ? "x" : "-"
        let orr = (mode & 0o004) != 0 ? "r" : "-"
        let ow = (mode & 0o002) != 0 ? "w" : "-"
        let ox = (mode & 0o001) != 0 ? "x" : "-"
        return "\(r)\(w)\(x)\(gr)\(gw)\(gx)\(orr)\(ow)\(ox)"
    }

    static func byteCount(_ bytes: Int64?) -> String {
        guard let bytes = bytes else { return "—" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
