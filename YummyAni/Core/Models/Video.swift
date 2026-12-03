import Foundation

struct Video: Decodable, Identifiable {
    let videoID: Int
    let data: VideoData?
    let number: String?
    let iframeURL: String?
    let index: Int?
    let duration: Int?
    let views: Int?
    let skips: SkipInfo?

    enum CodingKeys: String, CodingKey {
        case videoID = "video_id"
        case data
        case number
        case iframeURL = "iframe_url"
        case index
        case duration
        case views
        case skips
    }

    var id: Int { videoID }
    var playerName: String { data?.player ?? "Плеер" }
    var dubbingName: String { data?.dubbing ?? "Озвучка" }
    var playerID: Int? { data?.playerID }

    var episodeNumber: Int? {
        if let number, let parsed = Int(number) {
            return parsed
        }
        if let index {
            return index + 1
        }
        return nil
    }

    var sortValue: Int {
        episodeNumber ?? (index ?? 0)
    }

    var episodeTitle: String {
        if let episodeNumber {
            return Formatters.episodeLabel(episodeNumber)
        }
        if let number, !number.isEmpty {
            return "Серия \(number)"
        }
        return "Серия"
    }

    var durationText: String? {
        Formatters.duration(duration)
    }

    var playableURL: URL? {
        guard var raw = iframeURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if raw.hasPrefix("//") {
            raw = "https:" + raw
        }
        return URL(string: raw)
    }

    var isDirectMediaURL: Bool {
        guard let url = playableURL else { return false }
        let allowed = ["mp4", "m4v", "mov", "m3u8"]
        return allowed.contains(url.pathExtension.lowercased())
    }
}

struct VideoData: Decodable, Hashable {
    let player: String?
    let dubbing: String?
    let playerID: Int?

    enum CodingKeys: String, CodingKey {
        case player
        case dubbing
        case playerID = "player_id"
    }
}

struct SkipInfo: Decodable, Hashable {
    let opening: SkipSegment?
    let ending: SkipSegment?
}

struct SkipSegment: Decodable, Hashable {
    let time: Int?
    let length: Int?
}
