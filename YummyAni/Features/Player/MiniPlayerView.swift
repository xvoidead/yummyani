import SwiftUI

/// Маленькое окно плеера поверх вкладок. Тап разворачивает его обратно,
/// крестик завершает просмотр. Серия перезагружается на текущей секунде.
struct MiniPlayerView: View {
    @EnvironmentObject private var playback: PlaybackCoordinator
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.scenePhase) private var scenePhase

    let session: MiniPlayback

    @State private var pauseRequest: PlayerPauseRequest?
    @State private var pauseCounter = 0
    @State private var playRequest: PlayerPlayRequest?
    @State private var playCounter = 0
    @State private var pausedByScene = false
    @State private var pausedAt: Date?
    @State private var lastPosition: Double = 0
    @State private var lastDuration: Double?
    @State private var lastSavedAt = Date.distantPast

    private var video: Video? {
        session.videos.first(where: { $0.videoID == session.videoID })
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            stage
                .frame(width: 200, height: 112)
                .background(Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Слой поверх веб-плеера: любой тап разворачивает мини-окно,
            // а не уходит в управление iframe.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    expand()
                }

            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.black.opacity(0.62)))
                    .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .padding(6)
            .accessibilityLabel("Закрыть мини-плеер")
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Мини-плеер. Нажмите, чтобы развернуть")
        .onAppear {
            PlaybackAudioSession.activate()
        }
        .onChange(of: scenePhase) { _, phase in
            handleScenePhase(phase)
        }
    }

    @ViewBuilder
    private var stage: some View {
        if let video, let url = video.playableURL {
            if video.isDirectMediaURL {
                DirectVideoStage(
                    url: url,
                    resumePosition: session.position,
                    seekRequest: nil,
                    pauseRequest: pauseRequest,
                    playRequest: playRequest,
                    onProgress: handleProgress,
                    onEnded: { saveProgress(force: true) }
                )
            } else {
                WebPlayerView(
                    iframeURL: url,
                    resumePosition: session.position,
                    seekRequest: nil,
                    pauseRequest: pauseRequest,
                    playRequest: playRequest,
                    onProgress: handleProgress,
                    onEnded: { saveProgress(force: true) }
                )
            }
        } else {
            ZStack {
                Color.black
                Image(systemName: "play.slash")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private func handleProgress(_ position: Double, _ duration: Double?, _ force: Bool) {
        guard position.isFinite, position > 0.5 else { return }
        lastPosition = position
        lastDuration = duration ?? lastDuration
        playback.updateMiniPosition(position)

        let now = Date()
        if force || now.timeIntervalSince(lastSavedAt) >= 5 {
            lastSavedAt = now
            saveProgress(force: false)
        }
    }

    private func saveProgress(force: Bool) {
        guard let video, lastPosition > 0.5 else { return }
        library.updateProgress(
            animeID: session.anime.id,
            title: session.anime.title,
            animeURL: session.anime.animeURL,
            posterURL: session.anime.poster?.cardURL,
            video: video,
            position: lastPosition,
            duration: lastDuration
        )
    }

    private func close() {
        saveProgress(force: true)
        library.reloadWidgets()
        playback.closeMini()
        PlaybackAudioSession.deactivate()
    }

    private func expand() {
        saveProgress(force: true)
        playback.expand()
    }

    /// В фоне мини-плеер не должен играть в кармане: ставим на паузу и
    /// продолжаем, если пользователь вернулся быстро.
    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            saveProgress(force: true)
            guard !pausedByScene else { return }
            pausedByScene = true
            pausedAt = Date()
            pauseCounter += 1
            pauseRequest = PlayerPauseRequest(id: pauseCounter)
        case .active:
            guard pausedByScene else { return }
            pausedByScene = false
            let elapsed = pausedAt.map { Date().timeIntervalSince($0) } ?? .infinity
            pausedAt = nil
            guard elapsed < 120 else { return }
            playCounter += 1
            playRequest = PlayerPlayRequest(id: playCounter)
        default:
            break
        }
    }
}
