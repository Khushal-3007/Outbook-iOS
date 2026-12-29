import SwiftUI
import AVFoundation

private final class MovieSurface: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    let queue = AVQueuePlayer()
    var loop: AVPlayerLooper?
    override init(frame: CGRect) {
        super.init(frame: frame)
        guard let url = Bundle.main.url(forResource: "Gallery", withExtension: "mp4"),
              let screen = layer as? AVPlayerLayer else { return }
        queue.isMuted = true
        screen.videoGravity = .resizeAspectFill
        screen.player = queue
        loop = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
    }
    required init?(coder: NSCoder) { fatalError() }
}
private struct GalleryMovie: UIViewRepresentable {
    let playing: Bool
    func makeUIView(context: Context) -> MovieSurface { MovieSurface(frame: .zero) }
    func updateUIView(_ view: MovieSurface, context: Context) {
        if playing { view.queue.play() } else { view.queue.pause() }
    }
    static func dismantleUIView(_ view: MovieSurface, coordinator: ()) {
        view.queue.pause()
        view.loop?.disableLooping()
        view.queue.removeAllItems()
    }
}
struct GalleryBackground: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var low = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var visible = false
    let active: Bool
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Image("GalleryStill.jpg").resizable().scaledToFill()
                if !low && !reduced {
                    GalleryMovie(playing: active && visible && phase == .active)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }.frame(width: proxy.size.width, height: proxy.size.height).clipped()
        }
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            low = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
