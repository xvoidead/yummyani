import Foundation
import SwiftUI
import UIKit
import AVKit
import AVFoundation

struct PlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore

    let anime: Anime
    let videos: [Video]

    @State private var selectedVideoID: Int

    private let groups: [VideoGroup]

    init(anime: Anime, videos: [Video], initialVideoID: Int?) {
        self.anime = anime
        self.videos = videos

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
                parts.append(group.dubbing)
            }
            if !video.playerName.isEmpty {
                parts.append(video.playerName)
            }
        }
        return parts.isEmpty ? "Плеер" : parts.joined(separator: " · ")
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                stage
                controls
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            activateAudio()
            recordWatch()
        }
        .onDisappear {
            deactivateAudio()
        }
        .onChange(of: selectedVideoID) { _, _ in
            recordWatch()
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть плеер")

            VStack(alignment: .leading, spacing: 2) {
                Text(anime.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Menu {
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
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.12)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    // MARK: - Video

    private var stage: some View {
        ZStack {
            Color.black

            if let video = selectedVideo {
                VideoStage(video: video)
                    .id(video.videoID)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "play.slash")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                    Text("Это видео недоступно")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    // MARK: - Episode controls

    private var controls: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(selectedVideo.map { episodeTitle(for: $0) } ?? "Плеер")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)

                        if let group = currentGroup {
                            Text("\(group.dubbing) · \(group.player)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }

                    Spacer()

                    if let video = selectedVideo, let duration = video.durationText {
                        MetaChip(text: duration, icon: "clock")
                    }
                }

                if groups.count > 1 {
                    groupSelector
                }

                HStack {
                    Text("Серии")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)

                    if let group = currentGroup {
                        Text("\(group.episodeCount)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                    }

                    Spacer()
                }

                if let group = currentGroup {
                    episodeGrid(for: group)
                } else {
                    Text("Серии пока не добавлены.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }

                if let next = nextVideo {
                    Button {
                        selectedVideoID = next.videoID
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("Следующая серия")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                            Spacer()
                            if let number = next.episodeNumber {
                                Text("\(number)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                            }
                        }
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(Theme.stroke, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }

                footer
            }
            .padding(16)
            .padding(.bottom, 20)
        }
        .background(Color.black)
    }

    private var groupSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(groups) { group in
                    let isSelected = currentGroup?.id == group.id

                    Button {
                        select(group)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.dubbing)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isSelected ? Theme.background : Theme.textPrimary)
                                .lineLimit(1)

                            Text(group.player)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(isSelected ? Theme.background.opacity(0.65) : Theme.textTertiary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? Theme.accent : Theme.surface)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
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
                    selectedVideoID = video.videoID
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Text(episodeNumberLabel(for: video))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(isSelected ? Theme.background : Theme.textPrimary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if isWatched && !isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 7, weight: .black))
                                .foregroundStyle(Theme.background)
                                .frame(width: 12, height: 12)
                                .background(Circle().fill(Theme.success))
                                .padding(4)
                        }
                    }
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Theme.accent : Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isSelected ? Color.clear : Theme.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Видео воспроизводится сторонним плеером. Если серия не загрузилась, попробуйте другую озвучку или откройте страницу аниме на сайте.")
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(Theme.textTertiary)
                .lineSpacing(3)

            if let siteURL = anime.siteURL {
                Link(destination: siteURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Открыть на yummyani.me")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .padding(.top, 4)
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
            selectedVideoID = match.videoID
        }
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

private struct VideoStage: View {
    let video: Video

    var body: some View {
        Group {
            if let url = video.playableURL {
                if video.isDirectMediaURL {
                    DirectVideoStage(url: url)
                } else {
                    WebPlayerView(iframeURL: url)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                    Text("Плеер не отвечает")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .background(Color.black)
    }
}

private struct DirectVideoStage: View {
    let url: URL

    @State private var player: AVPlayer

    init(url: URL) {
        self.url = url
        _player = State(initialValue: AVPlayer(url: url))
    }

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                player.play()
            }
            .onDisappear {
                player.pause()
            }
    }
}
