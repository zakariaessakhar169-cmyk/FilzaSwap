import SwiftUI
import AVKit

/// Looping hero video for the home banner. Place `hero.mp4` inside the app bundle
/// (Sources/FileDeck/Assets/hero.mp4). If the file is absent, the banner falls
/// back to the animated gradient design below — no broken/mock player.
struct HeroVideoView: UIViewRepresentable {
    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        if let url = Bundle.main.url(forResource: "hero", withExtension: "mp4") {
            let player = AVPlayer(url: url)
            player.actionAtItemEnd = .none
            view.player = player
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: player.currentItem, queue: .main
            ) { _ in
                player.seek(to: .zero)
                player.play()
            }
            player.play()
        }
        return view
    }

    func updateUIView(_ uiView: PlayerView, context: Context) {}

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var player: AVPlayer? {
            get { (layer as? AVPlayerLayer)?.player }
            set { (layer as? AVPlayerLayer)?.player = newValue }
        }
        var videoGravity: AVLayerVideoGravity {
            get { (layer as? AVPlayerLayer)?.videoGravity ?? .resizeAspect }
            set { (layer as? AVPlayerLayer)?.videoGravity = newValue }
        }
    }
}

struct HeroBannerView: View {
    @Environment(\.accent) private var accent
    @State private var pulse = false
    private var hasHeroVideo: Bool {
        Bundle.main.url(forResource: "hero", withExtension: "mp4") != nil
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if hasHeroVideo {
                HeroVideoView()
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.radius, style: .continuous))
            } else {
                gradientBanner
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.radius, style: .continuous)
                .strokeBorder(AppTheme.cardStroke, lineWidth: 0.8)
        )
    }

    private var gradientBanner: some View {
        ZStack {
            LinearGradient(
                colors: [accent.opacity(0.55), Color(red: 0.05, green: 0.05, blue: 0.09), accent.opacity(0.25)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle()
                .fill(accent.opacity(pulse ? 0.30 : 0.12))
                .frame(width: 180, height: 180)
                .offset(x: 90, y: -40)
                .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: pulse)
            VStack(alignment: .leading, spacing: 6) {
                Text("FileDeck")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                Text("Browse · Transfer · Clean · Share")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
            }
            .padding(AppTheme.spacing)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .onAppear { pulse = true }
    }
}
