import SwiftUI
import AVFoundation

/// Свёрнутое состояние плеера. Хранит всё, что нужно, чтобы снова открыть
/// полноэкранный плеер с той же серии и секунды.
struct MiniPlayback: Identifiable {
    let id = UUID()
    let anime: Anime
    let videos: [Video]
    let videoID: Int
    let position: Double
    let ambientColor: Color
}

/// Запрос на разворачивание мини-плеера в полноэкранный.
struct FullscreenPlayback: Identifiable {
    let id = UUID()
    let anime: Anime
    let videos: [Video]
    let videoID: Int
    let position: Double
    let ambientColor: Color
}

/// Общее состояние воспроизведения. Живёт над вкладками, поэтому мини-плеер
/// переживает переход между экранами и разворачивается откуда угодно.
final class PlaybackCoordinator: ObservableObject {
    @Published private(set) var mini: MiniPlayback?
    @Published var fullscreen: FullscreenPlayback?

    /// Последняя известная позиция свёрнутого плеера. Обновляется мостом
    /// веб-плеера и нужна для разворачивания без потери секунды.
    private var miniPosition: Double = 0

    func minimize(
        anime: Anime,
        videos: [Video],
        videoID: Int,
        position: Double,
        ambientColor: Color
    ) {
        miniPosition = position.isFinite ? max(0, position) : 0
        mini = MiniPlayback(
            anime: anime,
            videos: videos,
            videoID: videoID,
            position: miniPosition,
            ambientColor: ambientColor
        )
        // Если мини-плеер открыт из полноэкранного окна, закрываем его.
        fullscreen = nil
    }

    func updateMiniPosition(_ position: Double) {
        guard position.isFinite, position > 0 else { return }
        miniPosition = position
    }

    func expand() {
        guard let mini else { return }
        fullscreen = FullscreenPlayback(
            anime: mini.anime,
            videos: mini.videos,
            videoID: mini.videoID,
            position: max(miniPosition, mini.position),
            ambientColor: mini.ambientColor
        )
        self.mini = nil
    }

    func closeMini() {
        mini = nil
        miniPosition = 0
    }

    /// Закрывает мини-плеер, когда начинается новое воспроизведение:
    /// два звука одновременно не нужны.
    func closeMiniIfNeeded() {
        if mini != nil {
            closeMini()
        }
    }

    func collapseFullscreen() {
        fullscreen = nil
    }
}

/// Общая аудиосессия для полноэкранного и мини-плеера: при сворачивании
/// звук не должен пропадать из-за деактивации сессии.
enum PlaybackAudioSession {
    static func activate() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback)
            try session.setActive(true)
        } catch {
            #if DEBUG
            print("Audio session error: \(error.localizedDescription)")
            #endif
        }
    }

    static func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
