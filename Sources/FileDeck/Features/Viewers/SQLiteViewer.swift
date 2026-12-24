import SwiftUI
import SQLite3

/// Read-only SQLite viewer: table picker + first 200 rows of the selected table.
final class SQLiteStore: ObservableObject {
    @Published var tables: [String] = []
    @Published var selected: String = ""
    @Published var columns: [String] = []
    @Published var rows: [[String]] = []
    @Published var errorMessage: String?

    private var db: OpaquePointer?

    func open(url: URL) {
        HotdogAccessManager.shared.grantForMutation(url: url)
        if let db { sqlite3_close(db); self.db = nil }
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            errorMessage = "Could not open database."; return
        }
        db = handle
        loadTables()
    }

    private func loadTables() {
        var statement: OpaquePointer?
        let sql = "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name;"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }
        var names: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let c = sqlite3_column_text(statement, 0) {
                names.append(String(cString: c))
            }
        }
        sqlite3_finalize(statement)
        tables = names
        if let first = names.first { select(table: first) }
    }

    func select(table: String) {
        selected = table
        // table names come from sqlite_master; escaped with double quotes below.
        let safe = table.replacingOccurrences(of: "\"", with: "\"\"")
        var statement: OpaquePointer?
        let sql = "SELECT * FROM \"\(safe)\" LIMIT 200;"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            errorMessage = "Query failed for \(table)"; return
        }
        let count = sqlite3_column_count(statement)
        columns = (0..<count).map { sqlite3_column_name(statement, $0).map { String(cString: $0) } ?? "col\($0)" }
        var out: [[String]] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let row = (0..<count).map { idx -> String in
                if let c = sqlite3_column_text(statement, idx) { return String(cString: c) }
                return "NULL"
            }
            out.append(row)
        }
        sqlite3_finalize(statement)
        rows = out
    }

    deinit { if let db { sqlite3_close(db) } }
}

struct SQLiteViewer: View {
    let url: URL
    @StateObject private var store = SQLiteStore()

    var body: some View {
        VStack(spacing: 0) {
            if store.tables.isEmpty {
                Text(store.errorMessage ?? "No tables found.").foregroundStyle(AppTheme.secondaryText)
            } else {
                Picker("Table", selection: Binding(get: { store.selected },
                                                    set: { store.select(table: $0) })) {
                    ForEach(store.tables, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .padding(8)
                Divider()
                ScrollView([.horizontal, .vertical]) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 10) {
                            ForEach(store.columns, id: \.self) { col in
                                Text(col).font(.caption.bold()).frame(minWidth: 90, alignment: .leading)
                            }
                        }
                        Divider()
                        ForEach(store.rows.indices, id: \.self) { i in
                            HStack(spacing: 10) {
                                ForEach(store.rows[i].indices, id: \.self) { j in
                                    Text(store.rows[i][j]).font(.caption)
                                        .frame(minWidth: 90, alignment: .leading)
                                }
                            }
                            Divider()
                        }
                    }
                    .padding()
                }
            }
        }
        .onAppear { store.open(url: url) }
    }
}
