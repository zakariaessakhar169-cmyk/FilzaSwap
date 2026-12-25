import SwiftUI

struct CleanerTabView: View {
    @Environment(\.accent) private var accent
    @StateObject private var scanner = CleanerScanner.shared
    @ObservedObject private var priv = PrivilegeManager.shared
    @State private var message: String?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    summaryCard
                    storageCard
                    if !priv.fullyRooted { limitationCard }
                    ForEach($scanner.categories) { $category in
                        categoryCard($category)
                    }
                }
                .padding()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Cleaner")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { Task { await scanner.scan() } } label: {
                        Label("Scan", systemImage: "magnifyingglass")
                    }
                    .disabled(scanner.scanning)
                }
            }
            .onAppear { Task { await scanner.scan() } }
        }
        .navigationViewStyle(.stack)
    }

    private var summaryCard: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Junk found").font(.caption).foregroundStyle(AppTheme.secondaryText)
                    Text(FileItem.byteCount(scanner.totalJunk))
                        .font(.largeTitle.bold()).foregroundStyle(accent)
                }
                Spacer()
                if scanner.scanning { ProgressView() }
            }
            HStack(spacing: 12) {
                Button { Task { await scanner.scan() } } label: {
                    Label("Scan", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                Button { Task { await scanner.clean() } } label: {
                    Label(scanner.cleaning ? "Cleaning…" : "Clean selected", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent).tint(accent)
                .disabled(scanner.totalJunk == 0 || scanner.cleaning)
            }
            if let message {
                Text(message).font(.caption).foregroundStyle(.green)
            }
        }
        .glassCard()
    }

    private var storageCard: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Free before").font(.caption).foregroundStyle(AppTheme.secondaryText)
                Text(FileItem.byteCount(scanner.beforeFree)).font(.headline)
            }
            Spacer()
            Image(systemName: "arrow.right").foregroundStyle(AppTheme.secondaryText)
            Spacer()
            VStack(alignment: .trailing) {
                Text("Free after").font(.caption).foregroundStyle(AppTheme.secondaryText)
                Text(FileItem.byteCount(scanner.afterFree)).font(.headline)
            }
            if scanner.freedBytes > 0 {
                Text("− \(FileItem.byteCount(scanner.freedBytes))")
                    .font(.callout.bold()).foregroundStyle(.green)
                    .padding(.leading, 8)
            }
        }
        .glassCard()
    }

    private var limitationCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Root-only categories locked", systemImage: "lock.shield")
                .font(.subheadline).foregroundStyle(AppTheme.destructive)
            Text(priv.limitationNote).font(.caption).foregroundStyle(AppTheme.secondaryText)
        }
        .glassCard()
    }

    private func categoryCard(_ binding: Binding<CleanCategory>) -> some View {
        let category = binding.wrappedValue
        let locked = category.rootedOnly && !priv.fullyRooted
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon(for: category.id))
                    .foregroundStyle(locked ? AppTheme.secondaryText : accent)
                VStack(alignment: .leading) {
                    Text(category.title).font(.headline)
                    Text(category.detail).font(.caption).foregroundStyle(AppTheme.secondaryText)
                }
                Spacer()
                if locked {
                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(AppTheme.secondaryText)
                } else {
                    Toggle("", isOn: binding.enabled).labelsHidden().tint(accent)
                }
            }
            HStack {
                Text("\(category.fileCount) items · \(FileItem.byteCount(category.size))")
                    .font(.caption).foregroundStyle(AppTheme.secondaryText)
                Spacer()
            }
        }
        .glassCard()
        .opacity(locked ? 0.55 : 1)
    }

    private func icon(for id: String) -> String {
        switch id {
        case "caches": return "trash.circle"
        case "tmp": return "doc.text.magnifyingglass"
        case "urlcache": return "wifi.router"
        case "imports": return "tray.and.arrow.down"
        case "otherapps": return "apps.iphone"
        case "system": return "cpu"
        case "apt": return "shippingbox"
        default: return "trash"
        }
    }
}
