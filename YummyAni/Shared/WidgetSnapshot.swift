import Foundation

enum SharedAppGroup {
    static let identifier = "group.com.yummyani.client"
    private static let snapshotFileName = "widget-snapshot.json"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    static var snapshotFileURL: URL? {
        containerURL?.appendingPathComponent(snapshotFileName)
    }

    static func saveSnapshot(_ snapshot: WidgetLibrarySnapshot) {
        guard let url = snapshotFileURL else { return }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: [.atomic])
    }

    static func loadSnapshot() -> WidgetLibrarySnapshot? {
        guard let url = snapshotFileURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(WidgetLibrarySnapshot.self, from: data)
    }
}

struct WidgetLibrarySnapshot: Codable {
    let updatedAt: Date
    let continueWatching: [WidgetAnimeItem]
    let watching: [WidgetAnimeItem]
    let favoritesCount: Int
    let totalListsCount: Int
}

struct WidgetAnimeItem: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let subtitle: String
    let posterURL: String?
    let episodeNumber: Int?
    let progressFraction: Double?
    let resumeLabel: String?
    let listTitle: String?
    let ratingText: String?

    var deepLinkURL: URL {
        URL(string: "yummyani://anime/\(id)")!
    }

    var posterRemoteURL: URL? {
        guard var raw = posterURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if raw.hasPrefix("//") {
            raw = "https:" + raw
        }
        if raw.hasPrefix("/") {
            return URL(string: "https://yummyani.me")!.appendingPathComponent(String(raw.dropFirst()))
        }
        return URL(string: raw)
    }
}
