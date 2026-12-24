import SwiftUI

struct FileRow: View {
    let item: FileItem
    let selected: Bool
    let multi: Bool
    @ObservedObject var model: FilesModel
    @Environment(\.accent) private var accent
    @State private var sharing = false

    private var subtitle: String {
        if item.isSymbolicLink, let target = item.symlinkTarget { return "→ \(target)" }
        if item.isDirectory { return Formatters.date(item.modificationDate) }
        return "\(FileItem.byteCount(item.size)) · \(Formatters.date(item.modificationDate))"
    }

    var body: some View {
        Button {
            if multi { toggleSelection() } else { model.open(item) }
        } label: {
            HStack(spacing: 12) {
                if multi {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? accent : AppTheme.secondaryText)
                }
                FileTypeIcon(type: item.type, name: item.name, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).lineLimit(1).foregroundStyle(.primary)
                    Text(subtitle).font(.caption).foregroundStyle(AppTheme.secondaryText).lineLimit(1)
                }
                Spacer()
                if item.isDirectory {
                    Image(systemName: "chevron.right").font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            .padding(10)
            .glassCard(14)
        }
        .buttonStyle(.plain)
        .contextMenu { menu }
        .sheet(isPresented: $sharing) { ShareSheet(urls: [item.url]) }
    }

    private func toggleSelection() {
        Haptics.light()
        if selected { model.selection.remove(item.url) } else { model.selection.insert(item.url) }
    }

    @ViewBuilder private var menu: some View {
        Button { model.open(item) } label: { Label("Open", systemImage: "eye") }
        Button { model.copySelectedSingle(item) } label: { Label("Copy", systemImage: "doc.on.doc") }
        Button { model.cutSelectedSingle(item) } label: { Label("Cut", systemImage: "scissors") }
        Button { model.beginRename(item) } label: { Label("Rename", systemImage: "pencil") }
        Button { model.infoItem = item } label: { Label("Info", systemImage: "info.circle") }
        if item.type == .zip || item.type == .tar || item.type == .gzip {
            Button { model.extract(item) } label: { Label("Extract", systemImage: "arrow.down.circle") }
        }
        Button { model.toggleFavorite(item) } label: {
            Label(model.stores.isFavorite(item.url.path) ? "Remove favorite" : "Favorite",
                  systemImage: "star")
        }
        Button { sharing = true } label: { Label("Share / Open-In", systemImage: "square.and.arrow.up") }
        Divider()
        Button(role: .destructive) { model.delete(item) } label: { Label("Delete", systemImage: "trash") }
    }
}

struct GridItemView: View {
    let item: FileItem
    let selected: Bool
    let multi: Bool
    @ObservedObject var model: FilesModel
    @Environment(\.accent) private var accent
    @State private var sharing = false

    var body: some View {
        Button {
            if multi {
                Haptics.light()
                if selected { model.selection.remove(item.url) } else { model.selection.insert(item.url) }
            } else { model.open(item) }
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    FileTypeIcon(type: item.type, name: item.name, size: 44)
                    if multi && selected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(accent)
                            .offset(x: 6, y: -6)
                    }
                }
                Text(item.name).font(.caption).lineLimit(2).multilineTextAlignment(.center)
                Text(FileItem.byteCount(item.size)).font(.system(size: 10))
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .frame(maxWidth: .infinity).padding(10)
            .glassCard(16)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { model.infoItem = item } label: { Label("Info", systemImage: "info.circle") }
            Button { sharing = true } label: { Label("Share", systemImage: "square.and.arrow.up") }
            Button(role: .destructive) { model.delete(item) } label: { Label("Delete", systemImage: "trash") }
        }
        .sheet(isPresented: $sharing) { ShareSheet(urls: [item.url]) }
    }
}

/// Bottom action bar shown while multi-selecting.
struct SelectionActionBar: View {
    @ObservedObject var model: FilesModel
    @Environment(\.accent) private var accent
    @State private var sharing = false

    var body: some View {
        HStack(spacing: 18) {
            actionButton("Copy", "doc.on.doc") { model.copySelected() }
            actionButton("Cut", "scissors") { model.cutSelected() }
            actionButton("Paste", "clipboard.fill",
                         enabled: !model.stores.clipboard.isEmpty) { model.paste() }
            actionButton("Zip", "archivebox") { model.zipSelected() }
            actionButton("Share", "square.and.arrow.up") { sharing = true }
            actionButton("Delete", "trash", destructive: true) { model.deleteSelected() }
        }
        .padding(12)
        .glassCard(20)
        .padding(.horizontal)
        .sheet(isPresented: $sharing) { ShareSheet(urls: model.selectedItems.map(\.url)) }
    }

    private func actionButton(_ title: String, _ icon: String,
                              enabled: Bool = true, destructive: Bool = false,
                              action: @escaping () -> Void) -> some View {
        Button {
            guard enabled else { return }
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                Text(title).font(.caption2)
            }
            .foregroundStyle(!enabled ? AppTheme.secondaryText : (destructive ? AppTheme.destructive : accent))
            .frame(maxWidth: .infinity)
        }
        .disabled(!enabled)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let urls: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
