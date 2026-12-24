import SwiftUI

/// Routes a file to the built-in viewer matching its type.
struct ViewerRouter: View {
    let item: FileItem

    var body: some View {
        Group {
            switch item.type {
            case .text:        TextViewerView(url: item.url)
            case .json:        JSONTreeView(url: item.url)
            case .plist:       PlistTreeView(url: item.url)
            case .sqlite:      SQLiteViewer(url: item.url)
            case .image:       ImageViewer(url: item.url)
            case .audio, .video: MediaPlayerView(url: item.url)
            case .pdf:         PDFViewer(url: item.url)
            case .zip, .tar, .gzip, .rar: ArchiveView(item: item)
            case .ipa, .tipa, .deb: PackageView(item: item)
            case .executable, .other: HexViewer(url: item.url)
            case .folder, .symlink:
                Text("Not a previewable file.").foregroundStyle(AppTheme.secondaryText)
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
