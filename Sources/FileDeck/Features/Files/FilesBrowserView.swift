import SwiftUI
import UniformTypeIdentifiers

struct AlertMessage: Identifiable {
    let id = UUID()
    let text: String
}

struct FilesBrowserView: View {
    @Environment(\.accent) private var accent
    @ObservedObject var model: FilesModel
    @ObservedObject private var prefs = PreferencesStore.shared
    @ObservedObject private var priv = PrivilegeManager.shared

    @State private var showJump = false
    @State private var showShare = false
    @State private var showRebuild = false
    @State private var importShown = false
    @State private var alert: AlertMessage?
    @State private var nameSheet: NameSheet.Context?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    if model.atHome { HeroBannerView() }
                    PathBar(model: model)
                    if model.atHome { homeSections } else { contentList }
                }
                .padding()
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Files")
            .toolbar { toolbar }
            .searchable(text: $model.query, prompt: "Search current folder")
            .fileImporter(isPresented: $importShown, allowedContentTypes: [.item],
                          allowsMultipleSelection: true) { result in
                handleImport(result)
            }
            .sheet(item: $model.infoItem) { FileInfoView(item: $0, model: model) }
            .sheet(item: $model.viewer) { ViewerRouter(item: $0) }
            .sheet(item: $model.renameItem) { item in RenameSheet(item: item, model: model) }
            .sheet(isPresented: $showJump) { pathJumpSheet }
            .sheet(isPresented: $showRebuild) { RebuildCacheSheet() }
            .sheet(isPresented: $showShare) { ShareSheet(urls: model.selectedItems.map(\.url)) }
            .sheet(item: $nameSheet) { sheet in nameEntrySheet(sheet) }
            .alert(item: $alert) { a in Alert(title: Text("Notice"), message: Text(a.text), dismissButton: .default(Text("OK"))) }
            .onChange(of: model.errorMessage) { msg in
                if let msg { alert = AlertMessage(text: msg); model.errorMessage = nil }
            }
            .safeAreaInset(edge: .bottom) {
                if model.multiSelect && !model.selection.isEmpty {
                    SelectionActionBar(model: model)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: Sections

    private var homeSections: some View {
        VStack(spacing: AppTheme.spacing) {
            locationsCard
            if !model.favoriteURLs().isEmpty { favoritesCard }
            if !model.recentURLs().isEmpty { recentCard }
            clipboardCard
        }
    }

    private var locationsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Locations").font(.headline)
            ForEach(FileSystemService.shared.standardLocations(showHidden: prefs.showHidden)) { loc in
                Button {
                    model.currentURL = loc.id; model.reload(); Haptics.light()
                } label: {
                    HStack(spacing: 12) {
                        FileTypeIcon(type: .folder, name: loc.name, size: 30)
                        Text(loc.name).foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(AppTheme.secondaryText)
                    }
                }
            }
        }
        .glassCard()
    }

    private var favoritesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Favorites", systemImage: "star.fill").font(.headline).foregroundStyle(accent)
            ForEach(model.favoriteURLs(), id: \.self) { url in
                HStack(spacing: 12) {
                    FileTypeIcon(type: url.hasDirectoryPath ? .folder : .other, name: url.lastPathComponent, size: 28)
                    Text(url.lastPathComponent).foregroundStyle(.primary)
                    Spacer()
                    Button(role: .destructive) { model.stores.removeFavorite(url.path) } label: {
                        Image(systemName: "star.slash")
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { model.currentURL = url; model.reload() }
            }
        }
        .glassCard()
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Recent", systemImage: "clock").font(.headline)
            ForEach(model.recentURLs()) { item in
                Button { model.open(item) } label: {
                    HStack(spacing: 12) {
                        FileTypeIcon(type: item.type, name: item.name, size: 28)
                        VStack(alignment: .leading) {
                            Text(item.name).lineLimit(1).foregroundStyle(.primary)
                            Text(Formatters.date(item.modificationDate)).font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                        Spacer()
                    }
                }
            }
        }
        .glassCard()
    }

    private var clipboardCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Clipboard history", systemImage: "doc.on.doc.fill").font(.headline)
            if model.stores.clipboard.isEmpty {
                Text("Nothing copied or cut in this session yet.").font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                ForEach(model.stores.clipboard) { entry in
                    HStack {
                        Image(systemName: entry.operation == .copy ? "doc.on.doc" : "scissors")
                        Text(URL(fileURLWithPath: entry.path).lastPathComponent).lineLimit(1)
                        Spacer()
                        Text(entry.operation == .copy ? "copy" : "cut")
                            .font(.caption).foregroundStyle(accent)
                    }
                    .font(.callout)
                }
                Button("Clear clipboard") { model.stores.clearClipboard() }
                    .font(.caption).foregroundStyle(AppTheme.destructive)
            }
        }
        .glassCard()
    }

    @ViewBuilder
    private var contentList: some View {
        if model.displayed.isEmpty {
            Text("This folder is empty.").foregroundStyle(AppTheme.secondaryText)
                .padding(40).frame(maxWidth: .infinity)
        } else if prefs.defaultView == .grid {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 12)], spacing: 12) {
                ForEach(model.displayed) { item in
                    GridItemView(item: item, selected: model.selection.contains(item.url),
                                 multi: model.multiSelect, model: model)
                }
            }
        } else {
            VStack(spacing: 8) {
                ForEach(model.displayed) { item in
                    FileRow(item: item, selected: model.selection.contains(item.url),
                            multi: model.multiSelect, model: model)
                }
            }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button {
                model.multiSelect.toggle()
                if !model.multiSelect { model.selection.removeAll() }
                Haptics.light()
            } label: {
                Image(systemName: model.multiSelect ? "checkmark.circle.fill" : "checkmark.circle")
                    .foregroundStyle(model.multiSelect ? accent : .primary)
            }
        }
        ToolbarItem(placement: .navigationBarLeading) {
            Button { importShown = true } label: { Image(systemName: "square.and.arrow.down") }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button { showRebuild = true; Haptics.medium() } label: {
                Label("Rebuild Icon Cache", systemImage: "arrow.triangle.2.circlepath.circle")
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Menu {
                ForEach(SortOption.allCases) { option in
                    Button { prefs.sortOption = option; model.reload() } label: {
                        Label(option.label, systemImage: option.icon)
                    }
                }
                Divider()
                Button { prefs.defaultView = prefs.defaultView == .list ? .grid : .list } label: {
                    Label(prefs.defaultView == .list ? "Grid view" : "List view",
                          systemImage: prefs.defaultView == .list ? "square.grid.2x2" : "list.bullet")
                }
            } label: { Image(systemName: "line.3.horizontal.decrease.circle") }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Menu {
                Button { nameSheet = .init(title: "New folder", action: { model.createFolder(named: $0) }) } label: {
                    Label("New folder", systemImage: "folder.badge.plus")
                }
                Button { nameSheet = .init(title: "New file", action: { model.createFile(named: $0) }) } label: {
                    Label("New file", systemImage: "doc.badge.plus")
                }
                Button { showJump = true } label: { Label("Go to path…", systemImage: "location") }
            } label: { Image(systemName: "plus") }
        }
    }

    // MARK: Sheets

    private var pathJumpSheet: some View {
        NavigationView {
            Form {
                TextField("/var/mobile/Containers", text: $model.pathInput)
                    .font(.system(.body, design: .monospaced))
                if !priv.unsandboxedAccess {
                    Text("hotd0g paths: /private/var/mobile/Containers/Data/Application, …/Media. /var itself is refused by design.")
                        .font(.caption).foregroundStyle(AppTheme.destructive)
                }
            }
            .navigationTitle("Jump to path")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showJump = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Go") { model.jump(to: model.pathInput); showJump = false; model.pathInput = "" }
                }
            }
        }
    }

    private func nameEntrySheet(_ context: NameSheet.Context) -> some View {
        NameSheet(context: context, presented: $nameSheet)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        let dest = FileSystemService.shared.documentsURL.appendingPathComponent("Imports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        for url in urls {
            let target = dest.appendingPathComponent(url.lastPathComponent)
            if let data = try? Data(contentsOf: url) { try? data.write(to: target) }
        }
        model.reload()
        Haptics.success()
    }
}

/// Editable name entry sheet used for New folder / New file / Rename.
struct NameSheet: View {
    struct Context: Identifiable {
        let id = UUID()
        let title: String
        var placeholder: String = "Name"
        var initial: String = ""
        let action: (String) -> Void
    }
    let context: Context
    @Binding var presented: Context?
    @State private var text: String

    init(context: Context, presented: Binding<Context?>) {
        self.context = context; _presented = presented
        _text = State(initialValue: context.initial)
    }

    var body: some View {
        NavigationView {
            Form {
                TextField(context.placeholder, text: $text)
            }
            .navigationTitle(context.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { presented = nil } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = text.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        context.action(trimmed); presented = nil
                    }
                }
            }
        }
    }
}

/// Breadcrumb path bar with a jump affordance.
struct PathBar: View {
    @ObservedObject var model: FilesModel
    @ObservedObject private var priv = PrivilegeManager.shared
    @Environment(\.accent) private var accent

    private var segments: [(String, URL)] {
        let parts = model.currentURL.path.components(separatedBy: "/").filter { !$0.isEmpty }
        var out: [(String, URL)] = []
        var accum = "/"
        for part in parts {
            accum = (accum as NSString).appendingPathComponent(part)
            out.append((part, URL(fileURLWithPath: accum)))
        }
        return out
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    if priv.unsandboxedAccess { model.currentURL = URL(fileURLWithPath: "/"); model.reload() }
                    else {
                        model.currentURL = URL(fileURLWithPath: "/private/var/mobile/Containers/Data/Application")
                        model.reload()
                    }
                } label: {
                    Label("/", systemImage: "folder")
                }
                .buttonStyle(.plain)
                ForEach(segments, id: \.1) { seg in
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(AppTheme.secondaryText)
                    Button {
                        model.currentURL = seg.1; model.reload()
                    } label: { Text(seg.0).lineLimit(1) }
                    .buttonStyle(.plain)
                }
            }
            .font(.callout)
            .foregroundStyle(accent)
            .padding(10)
            .glassCard()
        }
    }
}
