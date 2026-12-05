import Foundation

/// Элемент истории просмотров из `/video/last-watches` и `/video/watch-history`.
struct RemoteWatchEntry: Decodable {
    let animeID: Int
    let videoID: Int
    let title: String
    let animeURL: String?
    let poster: Poster?
    let endTime: Double?
    let duration: Double?
    let date: Int?
    let epTitle: String?
    let screenshot: RemoteWatchScreenshot?

    enum CodingKeys: String, CodingKey {
        case animeID = "anime_id"
        case videoID = "video_id"
        case title
        case animeURL = "anime_url"
        case poster
        case endTime = "end_time"
        case duration
        case date
        case epTitle = "ep_title"
        case screenshot
    }

    var episodeNumber: Int? {
        if let raw = screenshot?.episode?.trimmingCharacters(in: .whitespacesAndNewlines),
           let parsed = Int(raw), parsed > 0 {
            return parsed
        }
        if let epTitle = epTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !epTitle.isEmpty {
            if let parsed = Int(epTitle), parsed > 0 {
                return parsed
            }
            let digits = epTitle.split(whereSeparator: { !$0.isNumber }).first
            if let digits, let parsed = Int(digits), parsed > 0 {
                return parsed
            }
        }
        return nil
    }

    var updatedAt: Date {
        guard let date, date > 0 else { return Date.distantPast }
        return Date(timeIntervalSince1970: TimeInterval(date))
    }

    func toHistoryEntry() -> HistoryEntry? {
        let episode = episodeNumber ?? 1
        let position = endTime.flatMap { value -> Int? in
            guard value.isFinite, value >= 0 else { return nil }
            return Int(value.rounded())
        }
        let total = duration.flatMap { value -> Int? in
            guard value.isFinite, value > 0 else { return nil }
            return Int(value.rounded())
        }

        return HistoryEntry(
            animeID: animeID,
            title: title,
            animeURL: animeURL,
            posterURL: poster?.cardURL?.absoluteString,
            episodeNumber: episode,
            videoID: videoID,
            updatedAt: updatedAt,
            position: position,
            duration: total
        )
    }
}

struct RemoteWatchScreenshot: Decodable {
    let id: Int?
    let time: Double?
    let episode: String?
}
