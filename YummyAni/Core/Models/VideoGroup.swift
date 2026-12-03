import Foundation

struct VideoGroup: Identifiable {
    let id: String
    let dubbing: String
    let player: String
    let videos: [Video]

    var title: String { dubbing }
    var subtitle: String { player }
    var episodeCount: Int { videos.count }
}

enum VideoGrouping {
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

    static func group(containing videoID: Int, in groups: [VideoGroup]) -> VideoGroup? {
        groups.first(where: { group in
            group.videos.contains(where: { $0.videoID == videoID })
        })
    }
}
