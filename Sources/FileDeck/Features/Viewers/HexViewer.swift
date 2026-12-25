import SwiftUI

/// Hexadecimal viewer: offset, 16 bytes per row (hex + ASCII), read-only.
struct HexViewer: View {
    let url: URL
    @State private var rows: [HexRow] = []
    @State private var total = 0
    @State private var errorMessage: String?

    struct HexRow: Identifiable {
        let id = UUID()
        let offset: Int
        let bytes: [UInt8]
        var hex: String { bytes.map { String(format: "%02x", $0) }.joined(separator: " ") }
        var ascii: String {
            bytes.map { ($0 >= 32 && $0 < 127) ? Character(UnicodeScalar($0)) : Character(".") }
                .map(String.init).joined()
        }
    }

    var body: some View {
        Group {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(AppTheme.destructive).padding()
            } else if rows.isEmpty {
                ProgressView()
            } else {
                ScrollView {
                    Text("\(total) bytes · first \(rows.count * 16) shown")
                        .font(.caption).foregroundStyle(AppTheme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(rows) { row in
                            HStack(alignment: .top, spacing: 10) {
                                Text(String(format: "%08x", row.offset))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(AppTheme.secondaryText)
                                Text(row.hex)
                                    .font(.system(size: 11, design: .monospaced))
                                    .frame(width: 220, alignment: .leading)
                                Text(row.ascii)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8)
                        }
                    }
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        HotdogAccessManager.shared.grantForMutation(url: url)
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            total = Int((attrs[.size] as? NSNumber)?.int64Value ?? 0)
            let handle = try FileHandle(forReadingFrom: url)
            let data = handle.readData(ofLength: 4096 * 16)
            try? handle.close()
            let maxRows = 4096 // cap rendered rows for large binaries
            var out: [HexRow] = []
            let limit = min(data.count, maxRows * 16)
            var offset = 0
            while offset < limit {
                let end = min(offset + 16, limit)
                out.append(HexRow(offset: offset, bytes: [UInt8](data[offset..<end])))
                offset = end
            }
            rows = out
        } catch { errorMessage = error.localizedDescription }
    }
}
