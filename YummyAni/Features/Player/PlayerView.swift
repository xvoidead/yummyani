import Foundation
import SwiftUI
import UIKit
import AVKit
import AVFoundation

struct PlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var playback: PlaybackCoordinator

    let anime: Anime
    let videos: [Video]
    let ambientColor: Color
    let onVideoSelected: ((Int) -> Void)?

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedVideoID: Int
    @State private var countdown: Int?
    @State private var countdownTask: Task<Void, Never>?
    @State private var lastProgressSave = Date.distantPast
    @State private var lastServerWatchSync = Date.distantPast
    @State private var lastPosition: Double = 0
    @State private var lastDuration: Double?
    @State private var lastPositionVideoID: Int?
    @State private var currentPosition: Double = 0
    @State private var seekRequest: PlayerSeekRequest?
    @State private var seekCounter = 0
    @State private var pauseRequest: PlayerPauseRequest?
    @State private var pauseCounter = 0
    @State private var playRequest: PlayerPlayRequest?
    @State private var playCounter = 0
    @State private var pausedByScene = false
    @State private var scenePausedAt: Date?
    @State private var handoffResume: (videoID: Int, seconds: Double)?
    @State private var dismissedEndingPrompt = false
    @State private var sleepMode: PlayerSleepMode = .off
    @State private var sleepRemainingSeconds: Int?
    @State private var sleepTask: Task<Void, Never>?
    @State private var sleepTriggeredNotice = false
    @State private var isTheaterMode = false
    @State private var showEpisodeSheet = false
    @State private var isLandscapeHUDVisible = true
    @State private var collapseDrag: CGFloat = 0

    private let groups: [VideoGroup]

    init(
        anime: Anime,
        videos: [Video],
        initialVideoID: Int?,
        initialResume: (videoID: Int, seconds: Double)? = nil,
        ambientColor: Color = Theme.brand,
        onVideoSelected: ((Int) -> Void)? = nil
    ) {
        self.anime = anime
        self.videos = videos
        self.ambientColor = ambientColor
        self.onVideoSelected = onVideoSelected
        _handoffResume = State(initialValue: initialResume)

        let grouped = VideoGrouping.groups(from: videos)
        let fallback = grouped.first?.videos.first?.videoID ?? videos.first?.videoID ?? -1
        let resolved: Int
        if let initialVideoID, videos.contains(where: { $0.videoID == initialVideoID }) {
            resolved = initialVideoID
        } else {
            resolved = fallback
        }

        _selectedVideoID = State(initialValue: resolved)
        groups = grouped
    }

    private var isCompactHeight: Bool {
        verticalSizeClass == .compact
    }

    private var isFullStage: Bool {
        isCompactHeight || isTheaterMode
    }

    private var stageAspectRatio: CGFloat? {
        isCompactHeight ? nil : 16.0 / 9.0
    }

    private var selectedVideo: Video? {
        videos.first(where: { $0.videoID == selectedVideoID })
            ?? groups.first?.videos.first
    }

    private var currentGroup: VideoGroup? {
        guard let selectedVideo else { return groups.first }
        return groups.first(where: { group in
            group.videos.contains(where: { $0.videoID == selectedVideo.videoID })
        }) ?? groups.first
    }

    private var subtitle: String {
        var parts: [String] = []
        if let video = selectedVideo {
            if let number = video.episodeNumber {
                parts.append("Серия \(number)")
            }
            if let group = currentGroup {
                parts.append(group.cleanDubbing)
                parts.append(group.cleanPlayer)
            } else if !video.playerName.isEmpty {
                parts.append(video.playerName)
            }
        }
        return parts.isEmpty ? "Плеер" : parts.joined(separator: " · ")
    }

    var body: some View {
        ZStack {
            cinemaBackdrop

            VStack(spacing: 0) {
                if !isCompactHeight {
                    collapseHandle
                    topBar
                }

                if isFullStage {
                    Spacer(minLength: 0)
                }

                stage
                    .padding(.horizontal, isFullStage ? 0 : 12)
                    .padding(.top, isFullStage ? 0 : 8)

                if isTheaterMode && !isCompactHeight {
                    seekQuickBar
                        .padding(.horizontal, Theme.contentPadding)
                        .padding(.top, 14)
                }

                if isFullStage {
                    Spacer(minLength: 0)
                }

                if !isFullStage {
                    episodeQuickBar
                        .padding(.horizontal, Theme.contentPadding)
                        .padding(.top, 12)

                    seekQuickBar
                        .padding(.horizontal, Theme.contentPadding)
                        .padding(.top, 8)

                    controls
                }
            }
            .overlay(alignment: .top) {
                if isCompactHeight {
                    landscapeHUD
                }
            }
            .offset(y: max(0, collapseDrag))
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.88), value: isTheaterMode)
        .animation(.easeInOut(duration: 0.2), value: isLandscapeHUDVisible)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showEpisodeSheet) {
            episodeAndDubbingSheet
        }
        .onAppear {
            playback.closeMiniIfNeeded()
            UIApplication.shared.isIdleTimerDisabled = true
            activateAudio()
            recordWatch()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            countdownTask?.cancel()
            countdownTask = nil
            sleepTask?.cancel()
            sleepTask = nil
            flushProgress()
            library.reloadWidgets()
            if playback.mini == nil {
                deactivateAudio()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            handleScenePhase(phase)
        }
        .onChange(of: selectedVideoID) { _, newValue in
            onVideoSelected?(newValue)
            cancelAutoNext()
            currentPosition = 0
            seekRequest = nil
            dismissedEndingPrompt = false
            sleepTriggeredNotice = false
            lastPosition = 0
            lastDuration = nil
            lastPositionVideoID = nil
            lastProgressSave = .distantPast
            lastServerWatchSync = .distantPast
            recordWatch()
        }
    }

    private var cinemaBackdrop: some View {
        ZStack {
            (isFullStage ? Color.black : Theme.background)
                .ignoresSafeArea()

            if !isCompactHeight {
                RadialGradient(
                    colors: [
                        ambientColor.opacity(isTheaterMode ? 0.16 : 0.28),
                        ambientColor.opacity(0.06),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 10,
                    endRadius: 420
                )
                .ignoresSafeArea()
            }
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть плеер")

            Button {
                minimizePlayer()
            } label: {
                Image(systemName: "rectangle.compress.vertical")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Свернуть в мини-плеер")

            VStack(alignment: .leading, spacing: 2) {
                Text(anime.title)
                    .font(.app(14, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.app(11.5, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if isTheaterMode {
                Button {
                    showEpisodeSheet = true
                } label: {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Серии и озвучка")
            }

            if !alternativeEpisodeVideos.isEmpty {
                Button {
                    switchToAlternativePlayer()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Переключить на другой плеер")
            }

            Button {
                isTheaterMode.toggle()
            } label: {
                Image(systemName: isTheaterMode ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isTheaterMode ? Theme.brand : Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(
                        Circle().stroke(
                            isTheaterMode ? Theme.brand.opacity(0.55) : Color.white.opacity(0.12),
                            lineWidth: 1
                        )
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isTheaterMode ? "Выйти из режима кинотеатра" : "Режим кинотеатра")

            sleepTimerMenu

            moreActionsMenu
        }
        .padding(.horizontal, Theme.contentPadding)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .simultaneousGesture(collapseGesture)
    }

    /// Маленькая «ручка» над верхней панелью: за неё удобно тянуть вниз,
    /// чтобы свернуть плеер в мини-окно — как системный лист.
    private var collapseHandle: some View {
        ZStack {
            Capsule()
                .fill(Color.white.opacity(0.35))
                .frame(width: 40, height: 5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 22)
        .contentShape(Rectangle())
        .gesture(collapseGesture)
        .accessibilityLabel("Потяните вниз, чтобы свернуть плеер")
    }

    /// Свайп вниз по верхней панели или ручке. Если потянуть достаточно
    /// далеко — серия уходит в мини-плеер, иначе панель пружинит обратно.
    private var collapseGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .onChanged { value in
                let dy = value.translation.height
                let dx = value.translation.width
                guard dy > 12, dy > abs(dx) else { return }
                collapseDrag = dy * 0.9
            }
            .onEnded { value in
                let dy = value.translation.height
                let dx = value.translation.width
                let predicted = value.predictedEndTranslation.height
                let isDownward = dy > 0 && dy > abs(dx)
                if isDownward && (dy > 110 || predicted > 200) {
                    collapseDrag = 0
                    minimizePlayer()
                } else {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        collapseDrag = 0
                    }
                }
            }
    }

    private var landscapeHUD: some View {
        HStack {
            if isLandscapeHUDVisible {
                HStack(spacing: 8) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        minimizePlayer()
                    } label: {
                        Image(systemName: "rectangle.compress.vertical")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Свернуть в мини-плеер")

                    VStack(alignment: .leading, spacing: 1) {
                        Text(anime.title)
                            .font(.app(13, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.app(10.5, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 5) {
                        compactSeekButton(label: "-10", systemImage: "gobackward.10") {
                            seekBy(-10)
                        }
                        compactSeekButton(label: "+10", systemImage: "goforward.10") {
                            seekBy(10)
                        }
                        compactSeekButton(label: "+85с", systemImage: "forward.end.fill", accented: true) {
                            seekBy(85)
                        }
                    }

                    if let prev = previousVideo {
                        Button {
                            selectVideo(prev.videoID)
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 34, height: 34)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    if let next = nextVideo {
                        Button {
                            selectVideo(next.videoID)
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 34, height: 34)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        showEpisodeSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "list.bullet.rectangle")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Серии")
                                .font(.app(11, weight: .semibold))
                        }
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    if !alternativeEpisodeVideos.isEmpty {
                        Button {
                            switchToAlternativePlayer()
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 34, height: 34)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    sleepTimerMenu
                    moreActionsMenu

                    Button {
                        isLandscapeHUDVisible = false
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 32, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Скрыть панель")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                .transition(.move(edge: .top).combined(with: .opacity))
                .simultaneousGesture(collapseGesture)
            } else {
                Spacer()
                Button {
                    isLandscapeHUDVisible = true
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 36, height: 28)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Показать панель")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var moreActionsMenu: some View {
        Menu {
            if !alternativeEpisodeVideos.isEmpty {
                Menu {
                    ForEach(alternativeEpisodeVideos) { alt in
                        Button {
                            switchToPlayer(alt)
                        } label: {
                            let cleanDub = VideoGrouping.cleanLabel(alt.dubbingName, removingPrefixes: ["Озвучка "])
                            let cleanPl = VideoGrouping.cleanLabel(alt.playerName, removingPrefixes: ["Плеер "])
                            Text("\(cleanPl) · \(cleanDub)")
                        }
                    }
                } label: {
                    Label("Выбрать другой плеер", systemImage: "arrow.triangle.2.circlepath")
                }
            }

            if let siteURL = anime.siteURL {
                Link(destination: siteURL) {
                    Label("Открыть на сайте", systemImage: "safari")
                }
            }

            if let url = selectedVideo?.playableURL {
                Button {
                    UIPasteboard.general.string = url.absoluteString
                } label: {
                    Label("Скопировать ссылку плеера", systemImage: "doc.on.doc")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
    }

    private var sleepTimerMenu: some View {
        Menu {
            if sleepMode != .off {
                Button(role: .destructive) {
                    setSleepMode(.off)
                } label: {
                    Label("Выключить таймер сна", systemImage: "moon.slash")
                }
                Divider()
            }

            Button {
                setSleepMode(.afterEpisode)
            } label: {
                if sleepMode == .afterEpisode {
                    Label("После этой серии", systemImage: "checkmark")
                } else {
                    Label("После этой серии", systemImage: "stop.circle")
                }
            }

            ForEach([15, 30, 45, 60], id: \.self) { minutes in
                Button {
                    setSleepMode(.until(Date().addingTimeInterval(TimeInterval(minutes * 60))))
                } label: {
                    Label("Через \(minutes) мин", systemImage: "timer")
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: sleepMode == .off ? "moon" : "moon.fill")
                    .font(.system(size: 13, weight: .semibold))
                if let label = sleepBadgeLabel {
                    Text(label)
                        .font(.app(10, weight: .bold))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(sleepMode == .off ? Theme.textPrimary : Theme.brand)
            .padding(.horizontal, sleepBadgeLabel == nil ? 0 : 9)
            .frame(minWidth: 36, minHeight: 36)
            .background(
                Capsule()
                    .fill(sleepMode == .off ? AnyShapeStyle(Material.ultraThinMaterial) : AnyShapeStyle(Theme.brand.opacity(0.20)))
            )
            .overlay(
                Capsule()
                    .stroke(sleepMode == .off ? Color.white.opacity(0.12) : Theme.brand.opacity(0.5), lineWidth: 1)
            )
        }
        .accessibilityLabel("Режим сна")
    }

    private var sleepBadgeLabel: String? {
        switch sleepMode {
        case .off:
            return nil
        case .afterEpisode:
            return "1 с."
        case .until:
            return sleepRemainingSeconds.flatMap(Formatters.playbackTime)
        }
    }

    // MARK: - Video

    private var stage: some View {
        ZStack(alignment: .bottom) {
            Color.black

            if let video = selectedVideo {
                VideoStage(
                    video: video,
                    resumePosition: resumePosition(for: video),
                    seekRequest: seekRequest,
                    pauseRequest: pauseRequest,
                    playRequest: playRequest,
                    onProgress: { position, duration, force in
                        handleProgress(
                            video: video,
                            position: position,
                            duration: duration,
                            force: force
                        )
                    },
                    onEnded: {
                        handlePlaybackEnded(video: video)
                    }
                )
                .id(video.videoID)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "play.slash")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                    Text("Это видео недоступно")
                        .font(.app(13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            if canSkipOpening {
                skipOpeningButton
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            if canSkipEnding {
                skipEndingButton
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            if canPromptNextAtEnding {
                endingNextOverlay
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            if sleepTriggeredNotice {
                sleepNoticeBanner
                    .padding(10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let countdown {
                autoNextOverlay(countdown: countdown)
                    .padding(10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: isCompactHeight ? .infinity : nil)
        .aspectRatio(stageAspectRatio, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: isFullStage ? 0 : 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: isFullStage ? 0 : 16, style: .continuous)
                .stroke(isFullStage ? Color.clear : Color.white.opacity(0.10), lineWidth: 1)
        )
        .shadow(
            color: isFullStage ? .clear : ambientColor.opacity(0.24),
            radius: 20,
            y: 8
        )
        .animation(.easeInOut(duration: 0.2), value: countdown)
        .animation(.easeInOut(duration: 0.2), value: canSkipOpening)
        .animation(.easeInOut(duration: 0.2), value: canSkipEnding)
        .animation(.easeInOut(duration: 0.2), value: canPromptNextAtEnding)
        .animation(.easeInOut(duration: 0.2), value: sleepTriggeredNotice)
    }

    // MARK: - Opening skip

    private var openingSkipRange: ClosedRange<Double>? {
        guard let video = selectedVideo,
              let segment = video.skips?.opening,
              let start = segment.time,
              let length = segment.length,
              start >= 0,
              length > 5 else {
            return nil
        }

        let lower = Double(start)
        let upper = lower + Double(length)

        // Некорректные данные не должны перематывать серию в самый конец.
        let effectiveDuration = lastDuration ?? video.duration.map(Double.init)
        if let duration = effectiveDuration, duration > 0,
           upper >= duration - 1 {
            return nil
        }

        return lower...upper
    }

    private var canSkipOpening: Bool {
        guard let range = openingSkipRange else { return false }
        return currentPosition >= range.lowerBound
            && currentPosition < range.upperBound - 1
    }

    private var skipOpeningButton: some View {
        Button {
            skipOpening()
        } label: {
            HStack(spacing: 6) {
                Text("Пропустить опенинг")
                    .font(.app(11.5, weight: .bold))

                Image(systemName: "forward.end.fill")
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(.ultraThinMaterial, in: Capsule())
            .background(Capsule().fill(Theme.brand.opacity(0.75)))
            .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Пропустить опенинг")
    }

    private func skipOpening() {
        guard let video = selectedVideo,
              let range = openingSkipRange else {
            return
        }

        let target = range.upperBound
        seekCounter += 1
        seekRequest = PlayerSeekRequest(id: seekCounter, position: target)

        // Сразу прячем кнопку; если плеер не примет перемотку, прогресс
        // вернёт её обратно, и попытку можно повторить.
        currentPosition = target
        lastPosition = target
        lastPositionVideoID = video.videoID

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: - Ending skip & sleep banner

    private var endingSkipRange: ClosedRange<Double>? {
        guard let video = selectedVideo,
              let segment = video.skips?.ending,
              let start = segment.time,
              let length = segment.length,
              start > 30,
              length > 5 else {
            return nil
        }

        if let opening = openingSkipRange, Double(start) < opening.upperBound {
            return nil
        }

        let lower = Double(start)
        let upper = lower + Double(length)
        return lower...upper
    }

    private var hasPostCreditsScene: Bool {
        guard let range = endingSkipRange,
              let total = lastDuration ?? selectedVideo?.duration.map(Double.init),
              total > 0 else {
            return false
        }
        return (total - range.upperBound) > 15
    }

    private var canSkipEnding: Bool {
        guard hasPostCreditsScene,
              let range = endingSkipRange else {
            return false
        }
        return currentPosition >= range.lowerBound
            && currentPosition < range.upperBound - 1
    }

    private var canPromptNextAtEnding: Bool {
        guard !hasPostCreditsScene,
              nextVideo != nil,
              countdown == nil,
              sleepMode != .afterEpisode,
              !dismissedEndingPrompt,
              let range = endingSkipRange else {
            return false
        }
        return currentPosition >= range.lowerBound
            && currentPosition < range.upperBound
    }

    private var skipEndingButton: some View {
        Button {
            skipEnding()
        } label: {
            HStack(spacing: 6) {
                Text("Пропустить эндинг")
                    .font(.app(11.5, weight: .bold))

                Image(systemName: "forward.end.fill")
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(.ultraThinMaterial, in: Capsule())
            .background(Capsule().fill(Theme.brand.opacity(0.75)))
            .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Пропустить эндинг")
    }

    private var endingNextOverlay: some View {
        HStack(spacing: 6) {
            Button {
                playNextEpisode()
            } label: {
                HStack(spacing: 6) {
                    Text(nextVideo.flatMap(\.episodeNumber).map { "Следующая серия · \($0)" } ?? "Следующая серия")
                        .font(.app(11.5, weight: .bold))
                    Image(systemName: "forward.fill")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(.ultraThinMaterial, in: Capsule())
                .background(Capsule().fill(Theme.brand.opacity(0.82)))
                .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                dismissedEndingPrompt = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 32, height: 34)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Скрыть кнопку следующей серии")
        }
        .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
    }

    private var sleepNoticeBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "moon.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.brand)

            Text("Режим сна: воспроизведение остановлено")
                .font(.app(11.5, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            Spacer(minLength: 4)

            Button {
                sleepTriggeredNotice = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.brand.opacity(0.55), lineWidth: 1)
        )
        .frame(maxWidth: 360)
    }

    private func skipEnding() {
        guard let video = selectedVideo,
              let range = endingSkipRange else {
            return
        }

        let target = range.upperBound
        seekCounter += 1
        seekRequest = PlayerSeekRequest(id: seekCounter, position: target)

        currentPosition = target
        lastPosition = target
        lastPositionVideoID = video.videoID

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func autoNextOverlay(countdown: Int) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(nextVideo.flatMap { $0.episodeNumber }.map { "Серия \($0)" } ?? "Следующая серия")
                    .font(.app(10.5, weight: .bold))
                    .foregroundStyle(Theme.brand)

                Text("Автопереход через \(countdown)…")
                    .font(.app(12.5, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }

            Spacer(minLength: 4)

            Button("Отмена") {
                cancelAutoNext()
            }
            .font(.app(11.5, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .buttonStyle(.plain)

            Button {
                playNextEpisode()
            } label: {
                Text("Смотреть")
                    .font(.app(11.5, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Capsule().fill(Theme.brand))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.brand.opacity(0.55), lineWidth: 1)
        )
        .frame(maxWidth: 430)
    }

    // MARK: - Episode controls

    private var episodeQuickBar: some View {
        HStack(spacing: 8) {
            Button {
                if let prev = previousVideo {
                    selectVideo(prev.videoID)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .bold))
                    Text("Пред.")
                        .font(.app(12, weight: .semibold))
                }
                .foregroundStyle(previousVideo == nil ? Theme.textTertiary : Theme.textPrimary)
                .padding(.horizontal, 11)
                .frame(height: 34)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(previousVideo == nil)

            Spacer(minLength: 4)

            VStack(spacing: 1) {
                Text(selectedVideo.map { episodeTitle(for: $0) } ?? "Плеер")
                    .font(.app(13.5, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

                HStack(spacing: 5) {
                    if let group = currentGroup {
                        Text("\(group.cleanDubbing) · \(group.cleanPlayer)")
                    }
                    if let duration = selectedVideo?.durationText {
                        Text("· \(duration)")
                    }
                }
                .font(.app(10.5, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                if let next = nextVideo {
                    selectVideo(next.videoID)
                }
            } label: {
                HStack(spacing: 4) {
                    Text("След.")
                        .font(.app(12, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(nextVideo == nil ? Theme.textTertiary : Color.white)
                .padding(.horizontal, 11)
                .frame(height: 34)
                .background(
                    Capsule()
                        .fill(nextVideo == nil ? AnyShapeStyle(Material.ultraThinMaterial) : AnyShapeStyle(Theme.brand))
                )
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(nextVideo == nil)
        }
        .simultaneousGesture(collapseGesture)
    }

    private var seekQuickBar: some View {
        HStack(spacing: 8) {
            if let timerText = playbackTimerText {
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                    Text(timerText)
                        .font(.app(11.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
            }

            Spacer(minLength: 4)

            seekButton(title: "-10с", icon: "gobackward.10", accented: false) {
                seekBy(-10)
            }

            seekButton(title: "+10с", icon: "goforward.10", accented: false) {
                seekBy(10)
            }

            seekButton(title: "+85с", icon: "forward.end.fill", accented: true) {
                seekBy(85)
            }
        }
    }

    private func seekButton(
        title: String,
        icon: String,
        accented: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.app(11.5, weight: .bold))
                    .monospacedDigit()
            }
            .foregroundStyle(accented ? Theme.brand : Theme.textPrimary)
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(
                Capsule()
                    .fill(accented ? AnyShapeStyle(Theme.brand.opacity(0.16)) : AnyShapeStyle(Material.ultraThinMaterial))
            )
            .overlay(
                Capsule()
                    .stroke(accented ? Theme.brand.opacity(0.45) : Color.white.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Перемотка \(title)")
    }

    private func compactSeekButton(
        label: String,
        systemImage: String,
        accented: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 10.5, weight: .bold))
                Text(label)
                    .font(.app(10.5, weight: .bold))
                    .monospacedDigit()
            }
            .foregroundStyle(accented ? Theme.brand : Theme.textPrimary)
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(
                Capsule()
                    .fill(accented ? AnyShapeStyle(Theme.brand.opacity(0.18)) : AnyShapeStyle(Material.ultraThinMaterial))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Перемотка \(label)")
    }

    private var effectivePlaybackPosition: Double {
        if currentPosition > 0 {
            return currentPosition
        }
        if lastPosition > 0 {
            return lastPosition
        }
        if let selectedVideo {
            return resumePosition(for: selectedVideo)
        }
        return 0
    }

    private var playbackTimerText: String? {
        guard let currentText = Formatters.playbackTime(Int(effectivePlaybackPosition.rounded())) else {
            return nil
        }
        if let total = lastDuration ?? selectedVideo?.duration.map(Double.init),
           total > 0,
           let totalText = Formatters.playbackTime(Int(total.rounded())) {
            return "\(currentText) / \(totalText)"
        }
        return currentText
    }

    private func seekBy(_ delta: Double) {
        guard let video = selectedVideo else { return }
        let base = effectivePlaybackPosition
        var target = max(0, base + delta)
        if let total = lastDuration ?? video.duration.map(Double.init), total > 2 {
            target = min(target, max(0, total - 1))
        }

        seekCounter += 1
        seekRequest = PlayerSeekRequest(id: seekCounter, position: target)
        currentPosition = target
        lastPosition = target
        lastPositionVideoID = video.videoID

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private var controls: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if !groups.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Озвучка и плеер")
                                .font(.app(15, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                        }
                        .padding(.horizontal, Theme.contentPadding)

                        DubbingAndPlayerPicker(
                            groups: groups,
                            selectedGroup: currentGroup,
                            currentEpisodeNumber: selectedVideo?.episodeNumber,
                            onSelectGroup: { select($0) }
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text("Серии")
                            .font(.app(15, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)

                        if let group = currentGroup {
                            Text("\(group.episodeCount)")
                                .font(.app(11.5, weight: .bold))
                                .foregroundStyle(Theme.brand)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Theme.brand.opacity(0.16)))
                        }

                        Spacer()
                    }

                    if let group = currentGroup {
                        episodeGrid(for: group)
                    } else {
                        Text("Серии пока не добавлены.")
                            .font(.app(12.5, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(.horizontal, Theme.contentPadding)

                footer
                    .padding(.horizontal, Theme.contentPadding)
            }
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
    }

    private var episodeAndDubbingSheet: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if !groups.isEmpty {
                        DubbingAndPlayerPicker(
                            groups: groups,
                            selectedGroup: currentGroup,
                            currentEpisodeNumber: selectedVideo?.episodeNumber,
                            onSelectGroup: { select($0) }
                        )
                    }

                    if let group = currentGroup {
                        episodeGrid(for: group)
                            .padding(.horizontal, Theme.contentPadding)
                    }
                }
                .padding(.vertical, 16)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Серии и озвучка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") {
                        showEpisodeSheet = false
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func episodeGrid(for group: VideoGroup) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5),
            spacing: 8
        ) {
            ForEach(group.videos) { video in
                let isSelected = video.videoID == selectedVideo?.videoID
                let isWatched = library.isEpisodeWatched(
                    animeID: anime.id,
                    episodeNumber: video.episodeNumber ?? 0
                )

                Button {
                    selectVideo(video.videoID)
                    if showEpisodeSheet {
                        showEpisodeSheet = false
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Text(episodeNumberLabel(for: video))
                            .font(.app(12.5, weight: .semibold))
                            .foregroundStyle(isSelected ? Color.white : Theme.textPrimary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if isWatched && !isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 7, weight: .black))
                                .foregroundStyle(Theme.background)
                                .frame(width: 13, height: 13)
                                .background(Circle().fill(Theme.success))
                                .padding(4)
                        }
                    }
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isSelected ? Theme.brand : Theme.surfaceElevated.opacity(0.85))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isSelected ? Color.white.opacity(0.24) : Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Если плеер тормозит или не загружается, переключите источник выше или в шапке кнопкой «Плеер».")
                .font(.app(11.5, weight: .regular))
                .foregroundStyle(Theme.textTertiary)
                .lineSpacing(3)

            if let siteURL = anime.siteURL {
                Link(destination: siteURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Открыть на yummyani.me")
                            .font(.app(12, weight: .semibold))
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 14)
    }

    private var previousVideo: Video? {
        guard let group = currentGroup,
              let selectedVideo,
              let index = group.videos.firstIndex(where: { $0.videoID == selectedVideo.videoID }),
              index > 0 else {
            return nil
        }
        return group.videos[index - 1]
    }

    private var nextVideo: Video? {
        guard let group = currentGroup,
              let selectedVideo,
              let index = group.videos.firstIndex(where: { $0.videoID == selectedVideo.videoID }),
              index + 1 < group.videos.count else {
            return nil
        }
        return group.videos[index + 1]
    }

    private func select(_ group: VideoGroup) {
        let episodeNumber = selectedVideo?.episodeNumber
        let match = group.videos.first(where: { $0.episodeNumber == episodeNumber })
            ?? group.videos.first

        if let match {
            selectVideo(match.videoID)
        }
    }

    private func selectVideo(_ videoID: Int, preservingHandoff: Bool = false) {
        guard videoID != selectedVideoID else { return }
        if !preservingHandoff {
            handoffResume = nil
        }
        cancelAutoNext()
        currentPosition = 0
        seekRequest = nil
        selectedVideoID = videoID
    }

    private func episodeTitle(for video: Video) -> String {
        if let number = video.episodeNumber {
            return Formatters.episodeLabel(number)
        }
        return "Серия"
    }

    private func episodeNumberLabel(for video: Video) -> String {
        if let number = video.episodeNumber {
            return String(number)
        }
        if let number = video.number?.trimmed, !number.isEmpty {
            return number
        }
        return "•"
    }

    private func recordWatch() {
        guard let video = selectedVideo else { return }
        library.recordWatch(
            animeID: anime.id,
            title: anime.title,
            animeURL: anime.animeURL,
            posterURL: anime.poster?.cardURL,
            video: video
        )
    }

    private var alternativeEpisodeVideos: [Video] {
        guard let current = selectedVideo else { return [] }
        let episode = current.episodeNumber
        let sameEpisode = videos.filter { candidate in
            candidate.videoID != current.videoID &&
            (episode == nil || candidate.episodeNumber == episode)
        }
        let sameDub = sameEpisode.filter { $0.dubbingName == current.dubbingName }
        let otherDub = sameEpisode.filter { $0.dubbingName != current.dubbingName }
        return sameDub + otherDub
    }

    private func switchToAlternativePlayer() {
        guard let next = alternativeEpisodeVideos.first else { return }
        switchToPlayer(next)
    }

    private func switchToPlayer(_ target: Video) {
        if currentPosition > 5 {
            handoffResume = (videoID: target.videoID, seconds: currentPosition)
        } else if let current = selectedVideo {
            let existing = resumePosition(for: current)
            if existing > 5 {
                handoffResume = (videoID: target.videoID, seconds: existing)
            }
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        selectVideo(target.videoID, preservingHandoff: true)
    }

    private func setSleepMode(_ mode: PlayerSleepMode) {
        sleepTask?.cancel()
        sleepTask = nil
        sleepTriggeredNotice = false
        sleepMode = mode

        switch mode {
        case .off, .afterEpisode:
            sleepRemainingSeconds = nil
        case .until(let targetDate):
            sleepRemainingSeconds = max(1, Int(ceil(targetDate.timeIntervalSinceNow)))
            sleepTask = Task { @MainActor in
                while !Task.isCancelled {
                    let remaining = Int(ceil(targetDate.timeIntervalSinceNow))
                    if remaining <= 0 {
                        triggerSleepPause()
                        return
                    }
                    sleepRemainingSeconds = remaining
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
        }
    }

    private func triggerSleepPause() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepRemainingSeconds = nil
        sleepMode = .off
        cancelAutoNext()
        pauseCounter += 1
        pauseRequest = PlayerPauseRequest(id: pauseCounter)
        flushProgress()
        sleepTriggeredNotice = true
    }

    private func resumePosition(for video: Video) -> Double {
        if let handoff = handoffResume, handoff.videoID == video.videoID {
            return handoff.seconds
        }
        guard let entry = library.lastEpisode(for: anime.id),
              entry.videoID == video.videoID,
              let seconds = entry.resumeSeconds else {
            return 0
        }
        return Double(seconds)
    }

    private func handleProgress(video: Video, position: Double, duration: Double?, force: Bool) {
        // Пока плеер старой серии сообщает о закрытии, пользователь уже мог
        // выбрать следующую. Не перезаписываем её позицию старой серией.
        guard video.videoID == selectedVideoID else { return }
        guard position.isFinite, position > 0.5 else { return }

        currentPosition = position
        lastPosition = position
        lastDuration = duration ?? lastDuration
        lastPositionVideoID = video.videoID

        let now = Date()
        if force || now.timeIntervalSince(lastProgressSave) >= 4 {
            lastProgressSave = now
            library.updateProgress(
                animeID: anime.id,
                title: anime.title,
                animeURL: anime.animeURL,
                posterURL: anime.poster?.cardURL,
                video: video,
                position: position,
                duration: duration
            )
        }

        if account.hasSession, (force || now.timeIntervalSince(lastServerWatchSync) >= 15) {
            lastServerWatchSync = now
            let syncDuration = duration ?? lastDuration
            Task {
                await account.saveWatchProgress(
                    videoID: video.videoID,
                    position: position,
                    duration: syncDuration,
                    library: library
                )
            }
        }
    }

    /// Досохраняет позицию при закрытии плеера, в том числе для встроенных
    /// веб-плееров, которые не всегда успевают прислать последний прогресс.
    private func flushProgress() {
        guard let video = selectedVideo,
              lastPositionVideoID == video.videoID,
              lastPosition > 0.5 else {
            return
        }
        library.updateProgress(
            animeID: anime.id,
            title: anime.title,
            animeURL: anime.animeURL,
            posterURL: anime.poster?.cardURL,
            video: video,
            position: lastPosition,
            duration: lastDuration
        )
        if account.hasSession {
            let syncPos = lastPosition
            let syncDuration = lastDuration
            Task {
                await account.saveWatchProgress(
                    videoID: video.videoID,
                    position: syncPos,
                    duration: syncDuration,
                    library: library
                )
            }
        }
    }

    private func handlePlaybackEnded(video: Video) {
        guard video.videoID == selectedVideoID else { return }
        let finalDuration = lastDuration ?? video.duration.map(Double.init)
        if let finalDuration, finalDuration > 0 {
            library.updateProgress(
                animeID: anime.id,
                title: anime.title,
                animeURL: anime.animeURL,
                posterURL: anime.poster?.cardURL,
                video: video,
                position: finalDuration,
                duration: finalDuration
            )
            if account.hasSession {
                Task {
                    await account.saveWatchProgress(
                        videoID: video.videoID,
                        position: finalDuration,
                        duration: finalDuration,
                        library: library
                    )
                }
            }
        }

        if sleepMode == .afterEpisode {
            sleepMode = .off
            sleepRemainingSeconds = nil
            pauseCounter += 1
            pauseRequest = PlayerPauseRequest(id: pauseCounter)
            sleepTriggeredNotice = true
            return
        }

        startAutoNext()
    }

    private func startAutoNext() {
        guard nextVideo != nil, countdown == nil else { return }

        countdown = 5
        countdownTask?.cancel()
        countdownTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                guard let current = countdown else { return }

                if current <= 1 {
                    playNextEpisode()
                    return
                }
                countdown = current - 1
            }
        }
    }

    private func playNextEpisode() {
        guard let next = nextVideo else {
            cancelAutoNext()
            return
        }
        countdownTask?.cancel()
        countdownTask = nil
        countdown = nil
        selectVideo(next.videoID)
    }

    private func cancelAutoNext() {
        countdownTask?.cancel()
        countdownTask = nil
        countdown = nil
    }

    /// Свернуть в мини-плеер: сохраняем позицию, отдаём сессию общему
    /// координатору и закрываем полноэкранный плеер.
    private func minimizePlayer() {
        guard let video = selectedVideo else { return }
        flushProgress()
        playback.minimize(
            anime: anime,
            videos: videos,
            videoID: video.videoID,
            position: max(currentPosition, lastPosition),
            ambientColor: ambientColor
        )
    }

    /// Сворачивание приложения. Прямые mp4/m3u8 продолжают играть в
    /// «картинке в картинке» (AVPlayerViewController запускает её сам),
    /// встроенные веб-плееры ставим на паузу и возвращаем при возврате.
    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            flushProgress()
            if selectedVideo?.isDirectMediaURL == true {
                return
            }
            pauseForBackground()
        case .active:
            resumeAfterBackground()
        default:
            break
        }
    }

    private func pauseForBackground() {
        guard !pausedByScene else { return }
        pausedByScene = true
        scenePausedAt = Date()
        pauseCounter += 1
        pauseRequest = PlayerPauseRequest(id: pauseCounter)
    }

    private func resumeAfterBackground() {
        guard pausedByScene else { return }
        pausedByScene = false
        defer { scenePausedAt = nil }

        // Если приложение было свёрнуто давно, не включаем видео само:
        // пользователь мог вернуться совсем за другим.
        guard let pausedAt = scenePausedAt,
              Date().timeIntervalSince(pausedAt) < 300 else {
            return
        }

        playCounter += 1
        playRequest = PlayerPlayRequest(id: playCounter)
    }

    private func activateAudio() {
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

    private func deactivateAudio() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Идентификатор команды перемотки. Нужен, чтобы SwiftUI не применял
/// одну и ту же перемотку повторно при каждом обновлении представления.
struct PlayerSeekRequest: Equatable {
    let id: Int
    let position: Double
}

struct PlayerPauseRequest: Equatable {
    let id: Int
}

struct PlayerPlayRequest: Equatable {
    let id: Int
}

enum PlayerSleepMode: Equatable {
    case off
    case afterEpisode
    case until(Date)
}

private struct VideoStage: View {
    let video: Video
    let resumePosition: Double
    let seekRequest: PlayerSeekRequest?
    let pauseRequest: PlayerPauseRequest?
    let playRequest: PlayerPlayRequest?
    let onProgress: (Double, Double?, Bool) -> Void
    let onEnded: () -> Void

    var body: some View {
        Group {
            if let url = video.playableURL {
                if video.isDirectMediaURL {
                    DirectVideoStage(
                        url: url,
                        resumePosition: resumePosition,
                        seekRequest: seekRequest,
                        pauseRequest: pauseRequest,
                        playRequest: playRequest,
                        onProgress: onProgress,
                        onEnded: onEnded
                    )
                } else {
                    WebPlayerView(
                        iframeURL: url,
                        resumePosition: resumePosition,
                        seekRequest: seekRequest,
                        pauseRequest: pauseRequest,
                        playRequest: playRequest,
                        onProgress: onProgress,
                        onEnded: onEnded
                    )
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                    Text("Плеер не отвечает")
                        .font(.app(12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .background(Color.black)
    }
}

struct DirectVideoStage: View {
    let url: URL
    let resumePosition: Double
    let seekRequest: PlayerSeekRequest?
    let pauseRequest: PlayerPauseRequest?
    let playRequest: PlayerPlayRequest?
    let onProgress: (Double, Double?, Bool) -> Void
    let onEnded: () -> Void

    @State private var player: AVPlayer
    @State private var timeObserver: Any?
    @State private var endObserver: NSObjectProtocol?
    @State private var didStart = false

    init(
        url: URL,
        resumePosition: Double,
        seekRequest: PlayerSeekRequest?,
        pauseRequest: PlayerPauseRequest?,
        playRequest: PlayerPlayRequest?,
        onProgress: @escaping (Double, Double?, Bool) -> Void,
        onEnded: @escaping () -> Void
    ) {
        self.url = url
        self.resumePosition = resumePosition
        self.seekRequest = seekRequest
        self.pauseRequest = pauseRequest
        self.playRequest = playRequest
        self.onProgress = onProgress
        self.onEnded = onEnded
        _player = State(initialValue: AVPlayer(url: url))
    }

    var body: some View {
        PiPAwarePlayer(player: player)
            .onAppear {
                start()
            }
            .onDisappear {
                removeObservers()
                reportProgress(force: true)
                player.pause()
            }
            .onChange(of: seekRequest) { _, request in
                guard let request else { return }
                seek(to: request.position)
            }
            .onChange(of: pauseRequest) { _, request in
                guard request != nil else { return }
                reportProgress(force: true)
                player.pause()
            }
            .onChange(of: playRequest) { _, request in
                guard request != nil else { return }
                player.play()
            }
    }

    private func start() {
        guard !didStart else { return }
        didStart = true

        let target = max(0, resumePosition)
        let launch = {
            installObservers()
            if let request = seekRequest {
                seek(to: request.position)
            }
            player.play()
        }

        if target > 1 {
            player.seek(
                to: CMTime(seconds: target, preferredTimescale: 600),
                toleranceBefore: .zero,
                toleranceAfter: .zero
            ) { _ in
                DispatchQueue.main.async(execute: launch)
            }
        } else {
            launch()
        }
    }

    private func seek(to position: Double) {
        guard position.isFinite, position >= 0 else { return }
        player.seek(
            to: CMTime(seconds: position, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    private func installObservers() {
        removeObservers()

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1, preferredTimescale: 600),
            queue: .main
        ) { _ in
            reportProgress(force: false)
        }

        if let item = player.currentItem {
            endObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { _ in
                reportProgress(force: true)
                player.pause()
                onEnded()
            }
        }
    }

    private func removeObservers() {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    private func reportProgress(force: Bool) {
        let position = player.currentTime().seconds
        guard position.isFinite else { return }

        var duration: Double?
        if let itemDuration = player.currentItem?.duration.seconds,
           itemDuration.isFinite,
           itemDuration > 0 {
            duration = itemDuration
        }

        onProgress(max(0, position), duration, force)
    }
}

/// AVPlayerViewController вместо SwiftUI VideoPlayer нужен ради PiP:
/// при сворачивании приложения он сам продолжает показ в «картинке в картинке».
private struct PiPAwarePlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.updatesNowPlayingInfoCenter = true
        controller.videoGravity = .resizeAspect
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player {
            controller.player = player
        }
    }
}
