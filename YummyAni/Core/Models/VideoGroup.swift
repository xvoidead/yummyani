import Foundation

struct VideoGroup: Identifiable, Hashable {
    let id: String
    let dubbing: String
    let player: String
    let videos: [Video]

    var title: String { cleanDubbing }
    var subtitle: String { cleanPlayer }
    var episodeCount: Int { videos.count }

    /// Название озвучки без лишнего технического префикса «Озвучка ».
    var cleanDubbing: String {
        VideoGrouping.cleanLabel(dubbing, removingPrefixes: ["Озвучка "])
    }

    /// Название плеера без лишнего префикса «Плеер ».
    var cleanPlayer: String {
        VideoGrouping.cleanLabel(player, removingPrefixes: ["Плеер "])
    }

    static func == (lhs: VideoGroup, rhs: VideoGroup) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// Уникальная озвучка (или субтитры), объединяющая все доступные плееры.
struct DubbingOption: Identifiable, Hashable {
    let id: String
    let dubbing: String
    let displayName: String
    let groups: [VideoGroup]

    var maxEpisodeCount: Int {
        groups.map(\.episodeCount).max() ?? 0
    }

    var playerNames: [String] {
        groups.map(\.cleanPlayer)
    }

    static func == (lhs: DubbingOption, rhs: DubbingOption) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

enum VideoGrouping {
    static func cleanLabel(_ raw: String, removingPrefixes prefixes: [String]) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        for prefix in prefixes {
            let prefixLower = prefix.lowercased()
            if lower.hasPrefix(prefixLower) {
                let candidate = String(trimmed.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty {
                    return candidate
                }
            }
        }
        return trimmed
    }

    static func groups(from videos: [Video]) -> [VideoGroup] {
        var order: [String] = []
        var buckets: [String: [Video]] = [:]

        for video in videos {
            let key = "\(video.dubbingName)|\(video.playerName)"
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = []
            }
            buckets[key]?.append(video)
        }

        return order.compactMap { key in
            guard let items = buckets[key], !items.isEmpty else { return nil }
            let sorted = items.sorted { lhs, rhs in
                if lhs.sortValue == rhs.sortValue {
                    return lhs.videoID < rhs.videoID
                }
                return lhs.sortValue < rhs.sortValue
            }
            let first = sorted[0]
            return VideoGroup(
                id: key,
                dubbing: first.dubbingName,
                player: first.playerName,
                videos: sorted
            )
        }
    }

    /// Группирует варианты видео по названию озвучки, чтобы не дублировать
    /// одну и ту же студию для каждого плеера.
    static func dubbings(from groups: [VideoGroup]) -> [DubbingOption] {
        var order: [String] = []
        var buckets: [String: [VideoGroup]] = [:]

        for group in groups {
            let key = group.cleanDubbing.lowercased()
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = []
            }
            buckets[key]?.append(group)
        }

        return order.compactMap { key in
            guard let items = buckets[key], let first = items.first else { return nil }
            return DubbingOption(
                id: key,
                dubbing: first.dubbing,
                displayName: first.cleanDubbing,
                groups: items
            )
        }
    }

    /// Подбирает подходящий плеер при переключении озвучки, стараясь сохранить
    /// текущий плеер и доступность выбранной серии.
    static func preferredGroup(
        in option: DubbingOption,
        matchingEpisode episodeNumber: Int?,
        preferredPlayer: String?
    ) -> VideoGroup? {
        if let preferredPlayer,
           let samePlayer = option.groups.first(where: { $0.cleanPlayer.caseInsensitiveCompare(preferredPlayer) == .orderedSame }),
           episodeNumber == nil || samePlayer.videos.contains(where: { $0.episodeNumber == episodeNumber }) {
            return samePlayer
        }
        if let episodeNumber,
           let withEpisode = option.groups.first(where: { $0.videos.contains(where: { $0.episodeNumber == episodeNumber }) }) {
            return withEpisode
        }
        return option.groups.first
    }

    static func group(containing videoID: Int, in groups: [VideoGroup]) -> VideoGroup? {
        groups.first(where: { group in
            group.videos.contains(where: { $0.videoID == videoID })
        })
    }
}
