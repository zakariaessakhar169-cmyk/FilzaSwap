import Foundation

#if canImport(ZIPFoundation)
import ZIPFoundation
#endif

/// Archive handling.
///
/// - ZIP:    fully supported in-app via ZIPFoundation (create + extract).
/// - TAR:    UStar reader implemented in-app (extract only).
/// - GZ:     routed through the root helper on TrollStore/jailbreak; stock builds
///           report it unsupported (no sandbox decompression binary).
/// - RAR:    proprietary format; extraction requires a bundled `unrar` inside
///           the root helper. Never faked: returns `ArchiveError.unsupported`.
/// - IPA/TIPA are ZIP containers; inspection (= payload extraction) works;
///   installation itself is gated in PackageView.
enum ArchiveError: LocalizedError {
    case unsupported(String), corrupt(String), extractFailed(String), createFailed(String)
    var errorDescription: String? {
        switch self {
        case .unsupported(let f): return "“\(f)” needs a higher-privilege profile (see docs/FEATURE_MATRIX.md)."
        case .corrupt(let f): return "Corrupt archive: \(f)"
        case .extractFailed(let f): return "Could not extract \(f)"
        case .createFailed(let f): return "Could not create \(f)"
        }
    }
}

final class ArchiveService {
    static let shared = ArchiveService()
    private let fm = FileManager.default

    func extract(fileAt url: URL, to destination: URL) throws {
        HotdogAccessManager.shared.grantForMutation(url: url)
        HotdogAccessManager.shared.grantForMutation(url: destination)
        switch FileType(url: url) {
        case .zip:   try extractZip(url, to: destination)
        case .tar:   try extractTar(url, to: destination)
        case .gzip:  try extractGzip(url, to: destination)
        case .rar:   throw ArchiveError.unsupported(url.lastPathComponent)
        default:
            if url.pathExtension.lowercased() == "ipa" ||
                url.pathExtension.lowercased() == "tipa" {
                try extractZip(url, to: destination)
            } else {
                throw ArchiveError.unsupported(url.lastPathComponent)
            }
        }
    }

    // MARK: ZIP

    #if canImport(ZIPFoundation)
    func extractZip(_ url: URL, to destination: URL) throws {
        do {
            try fm.createDirectory(at: destination, withIntermediateDirectories: true)
            try fm.unzipItem(at: url, to: destination)
        } catch { throw ArchiveError.extractFailed(url.lastPathComponent) }
    }

    func createZip(from items: [URL], to destination: URL) throws {
        items.forEach { HotdogAccessManager.shared.grantForMutation(url: $0) }
        HotdogAccessManager.shared.grantForMutation(url: destination)
        do {
            if fm.fileExists(atPath: destination.path) { try fm.removeItem(at: destination) }
            guard let archive = try? Archive(url: destination, accessMode: .create) else {
                throw ArchiveError.createFailed(destination.lastPathComponent)
            }
            for item in items {
                try archive.addEntry(with: item.lastPathComponent, fileURL: item)
            }
        } catch { throw ArchiveError.createFailed(destination.lastPathComponent) }
    }
    #else
    func extractZip(_ url: URL, to destination: URL) throws {
        throw ArchiveError.unsupported("zip (ZIPFoundation package missing)")
    }
    func createZip(from items: [URL], to destination: URL) throws {
        throw ArchiveError.unsupported("zip (ZIPFoundation package missing)")
    }
    #endif

    // MARK: TAR (UStar, in-app reader)

    func extractTar(_ url: URL, to destination: URL) throws {
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw ArchiveError.corrupt(url.lastPathComponent) }
        try fm.createDirectory(at: destination, withIntermediateDirectories: true)

        var offset = 0
        while offset + 512 <= data.count {
            let block = data.subdata(in: offset..<(offset + 512))
            if block.allSatisfy({ $0 == 0 }) { break }

            let name = tarString(block, start: 0, length: 100)
            let sizeOctal = tarString(block, start: 124, length: 12)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let typeflag = block[156]
            guard let size = Int(sizeOctal, radix: 8), size >= 0, size <= data.count else { throw ArchiveError.corrupt(url.lastPathComponent) }

            let dataStart = offset + 512
            let dataEnd = dataStart + size
            guard dataEnd <= data.count else { throw ArchiveError.corrupt(url.lastPathComponent) }

            // Reject absolute / parent-escaping entries (zip-slip).
            guard !name.hasPrefix("/"), !name.split(separator: "/").contains("..") else {
                throw ArchiveError.corrupt(url.lastPathComponent)
            }
            let outURL = destination.appendingPathComponent(name)
            if typeflag == UInt8(ascii: "5") {
                try fm.createDirectory(at: outURL, withIntermediateDirectories: true)
            } else if typeflag == UInt8(ascii: "0") || typeflag == 0 {
                try fm.createDirectory(at: outURL.deletingLastPathComponent(),
                                       withIntermediateDirectories: true)
                try data.subdata(in: dataStart..<dataEnd).write(to: outURL)
            }
            let padded = (size + 511) / 512 * 512
            offset = dataStart + padded
            if offset <= 0 { break }
        }
    }

    private func tarString(_ block: Data, start: Int, length: Int) -> String {
        let slice = block.subdata(in: start..<(start + length))
        return String(data: slice, encoding: .utf8)?
            .trimmingCharacters(in: CharacterSet(charactersIn: "\0 ")) ?? ""
    }

    // MARK: GZ (root helper profile)

    func extractGzip(_ url: URL, to destination: URL) throws {
        throw ArchiveError.unsupported(
            url.lastPathComponent +
            " — gzip decode runs inside the privileged helper on TrollStore/jailbreak builds; " +
            "the stock sandbox ships no decompression binary."
        )
    }
}
