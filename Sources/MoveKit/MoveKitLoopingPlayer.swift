#if canImport(AVFoundation) && canImport(SwiftUI) && (os(iOS) || os(macOS) || os(tvOS) || os(visionOS))
import AVFoundation
import SwiftUI

#if os(iOS) || os(tvOS) || os(visionOS)
import UIKit
#elseif os(macOS)
import AppKit
import QuartzCore
#endif

/// Muted, looping SwiftUI video player built on `AVQueuePlayer` and `AVPlayerLooper`.
///
/// Designed for inline exercise animations:
/// - Plays loopable H.264 MP4 clips without playback controls chrome.
/// - Muted by default and mixes with background workout music on iOS/tvOS/visionOS.
/// - Displays an optional first-frame poster behind the video while buffering or when
///   Reduce Motion is enabled.
/// - Compiles cleanly across iOS, macOS, tvOS, and visionOS targets.
public struct MoveKitLoopingPlayer: View {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    public let videoURL: URL
    public let posterURL: URL?
    public let isPlaying: Bool
    public let isMuted: Bool
    public let videoGravity: AVLayerVideoGravity
    public let respectsReduceMotion: Bool
    public let mixWithBackgroundAudio: Bool

    /// Creates a looping player from resolved video and optional poster URLs.
    public init(
        videoURL: URL,
        posterURL: URL? = nil,
        isPlaying: Bool = true,
        isMuted: Bool = true,
        videoGravity: AVLayerVideoGravity = .resizeAspect,
        respectsReduceMotion: Bool = true,
        mixWithBackgroundAudio: Bool = true
    ) {
        self.videoURL = videoURL
        self.posterURL = posterURL
        self.isPlaying = isPlaying
        self.isMuted = isMuted
        self.videoGravity = videoGravity
        self.respectsReduceMotion = respectsReduceMotion
        self.mixWithBackgroundAudio = mixWithBackgroundAudio
    }

    /// Creates a looping player directly from a `MoveKitExercise` and `ExerciseMediaResolver`.
    public init(
        exercise: MoveKitExercise,
        resolver: ExerciseMediaResolver = ExerciseMediaResolver(mode: .preview),
        isPlaying: Bool = true,
        isMuted: Bool = true,
        videoGravity: AVLayerVideoGravity = .resizeAspect,
        respectsReduceMotion: Bool = true,
        mixWithBackgroundAudio: Bool = true
    ) {
        let media = resolver.resolve(exercise)
        self.init(
            videoURL: media.videoURL,
            posterURL: media.posterURL,
            isPlaying: isPlaying,
            isMuted: isMuted,
            videoGravity: videoGravity,
            respectsReduceMotion: respectsReduceMotion,
            mixWithBackgroundAudio: mixWithBackgroundAudio
        )
    }

    private var shouldPlay: Bool {
        isPlaying && !(respectsReduceMotion && accessibilityReduceMotion)
    }

    private var posterContentMode: ContentMode {
        videoGravity == .resizeAspectFill ? .fill : .fit
    }

    public var body: some View {
        ZStack {
            if let posterURL {
                AsyncImage(url: posterURL) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .aspectRatio(contentMode: posterContentMode)
                    } else {
                        Color.clear
                    }
                }
            }

            if shouldPlay || posterURL == nil {
                MoveKitPlayerSurface(
                    videoURL: videoURL,
                    isPlaying: shouldPlay,
                    isMuted: isMuted,
                    videoGravity: videoGravity,
                    mixWithBackgroundAudio: mixWithBackgroundAudio
                )
            }
        }
        .clipped()
    }
}

internal final class MoveKitLoopingCoordinator {
    let player: AVQueuePlayer
    private var looper: AVPlayerLooper?
    private var currentURL: URL?

    init() {
        let queuePlayer = AVQueuePlayer()
        queuePlayer.isMuted = true
        queuePlayer.preventsDisplaySleepDuringVideoPlayback = false
        self.player = queuePlayer
    }

    func update(
        url: URL,
        isPlaying: Bool,
        isMuted: Bool,
        videoGravity: AVLayerVideoGravity,
        mixWithBackgroundAudio: Bool,
        playerLayer: AVPlayerLayer
    ) {
        if playerLayer.player !== player {
            playerLayer.player = player
        }
        if playerLayer.videoGravity != videoGravity {
            playerLayer.videoGravity = videoGravity
        }

        if mixWithBackgroundAudio {
            #if os(iOS) || os(tvOS) || os(visionOS)
            try? AVAudioSession.sharedInstance().setCategory(
                .ambient,
                options: [.mixWithOthers]
            )
            #endif
        }

        if currentURL != url {
            currentURL = url
            player.pause()
            looper?.disableLooping()
            looper = nil
            player.removeAllItems()

            let templateItem = AVPlayerItem(url: url)
            looper = AVPlayerLooper(player: player, templateItem: templateItem)
        }

        player.isMuted = isMuted
        player.preventsDisplaySleepDuringVideoPlayback = false

        if isPlaying {
            if player.timeControlStatus != .playing {
                player.play()
            }
        } else {
            player.pause()
        }
    }

    func stop() {
        player.pause()
        looper?.disableLooping()
        looper = nil
        player.removeAllItems()
        currentURL = nil
    }
}

#if os(iOS) || os(tvOS) || os(visionOS)
private final class PlayerLayerUIView: UIView {
    override static var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private struct MoveKitPlayerSurface: UIViewRepresentable {
    let videoURL: URL
    let isPlaying: Bool
    let isMuted: Bool
    let videoGravity: AVLayerVideoGravity
    let mixWithBackgroundAudio: Bool

    func makeCoordinator() -> MoveKitLoopingCoordinator {
        MoveKitLoopingCoordinator()
    }

    func makeUIView(context: Context) -> PlayerLayerUIView {
        let view = PlayerLayerUIView()
        context.coordinator.update(
            url: videoURL,
            isPlaying: isPlaying,
            isMuted: isMuted,
            videoGravity: videoGravity,
            mixWithBackgroundAudio: mixWithBackgroundAudio,
            playerLayer: view.playerLayer
        )
        return view
    }

    func updateUIView(_ uiView: PlayerLayerUIView, context: Context) {
        context.coordinator.update(
            url: videoURL,
            isPlaying: isPlaying,
            isMuted: isMuted,
            videoGravity: videoGravity,
            mixWithBackgroundAudio: mixWithBackgroundAudio,
            playerLayer: uiView.playerLayer
        )
    }

    static func dismantleUIView(_ uiView: PlayerLayerUIView, coordinator: MoveKitLoopingCoordinator) {
        uiView.playerLayer.player = nil
        coordinator.stop()
    }
}
#elseif os(macOS)
private final class PlayerLayerNSView: NSView {
    let playerLayer = AVPlayerLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func makeBackingLayer() -> CALayer {
        playerLayer
    }

    override func layout() {
        super.layout()
        playerLayer.frame = bounds
    }
}

private struct MoveKitPlayerSurface: NSViewRepresentable {
    let videoURL: URL
    let isPlaying: Bool
    let isMuted: Bool
    let videoGravity: AVLayerVideoGravity
    let mixWithBackgroundAudio: Bool

    func makeCoordinator() -> MoveKitLoopingCoordinator {
        MoveKitLoopingCoordinator()
    }

    func makeNSView(context: Context) -> PlayerLayerNSView {
        let view = PlayerLayerNSView()
        context.coordinator.update(
            url: videoURL,
            isPlaying: isPlaying,
            isMuted: isMuted,
            videoGravity: videoGravity,
            mixWithBackgroundAudio: mixWithBackgroundAudio,
            playerLayer: view.playerLayer
        )
        return view
    }

    func updateNSView(_ nsView: PlayerLayerNSView, context: Context) {
        context.coordinator.update(
            url: videoURL,
            isPlaying: isPlaying,
            isMuted: isMuted,
            videoGravity: videoGravity,
            mixWithBackgroundAudio: mixWithBackgroundAudio,
            playerLayer: nsView.playerLayer
        )
    }

    static func dismantleNSView(_ nsView: PlayerLayerNSView, coordinator: MoveKitLoopingCoordinator) {
        nsView.playerLayer.player = nil
        coordinator.stop()
    }
}
#endif
#endif
