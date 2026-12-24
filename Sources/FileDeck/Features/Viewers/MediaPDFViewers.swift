import SwiftUI
import AVKit
import PDFKit

/// Local image preview (fit-to-screen; long-press offers the share sheet elsewhere).
struct ImageViewer: View {
    let url: URL

    var body: some View {
        let _ = HotdogAccessManager.shared.grantForMutation(url: url)
        return ScrollView([.horizontal, .vertical]) {
            if let image = UIImage(contentsOfFile: url.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
            } else {
                Text("Image could not be decoded.")
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }
}

/// Audio and video playback using the system player.
struct MediaPlayerView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        HotdogAccessManager.shared.grantForMutation(url: url)
        let controller = AVPlayerViewController()
        controller.player = AVPlayer(url: url)
        controller.player?.play()
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}
}

/// PDF viewer backed by PDFKit.
struct PDFViewer: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        HotdogAccessManager.shared.grantForMutation(url: url)
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        if let document = PDFDocument(url: url) {
            view.document = document
        }
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}
