import Foundation
import Combine

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favorites: [StoredAnime] = []
    @Published private(set) var history: [HistoryEntry] = []

    private let defaults: UserDefaults
    private let favoritesKey = "yummyani.favorites.v1"
    private let historyKey = "yummyani.history.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    var continueWatching: [HistoryEntry] {
        var seen = Set<Int>()
        var result: [HistoryEntry] = []
        for entry in history.sorted(by: { $0.updatedAt > $1.updatedAt }) {
            guard !seen.contains(entry.animeID) else { continue }
            seen.insert(entry.animeID)
            result.append(entry)
        }
        return Array(result.prefix(8))
    }

    func isFavorite(_ animeID: Int) -> Bool {
        favorites.contains(where: { $0.id == animeID })
    }

    func toggleFavorite(_ anime: Anime) {
        if let index = favorites.firstIndex(where: { $0.id == anime.id }) {
            favorites.remove(at: index)
        } else {
            favorites.insert(StoredAnime(anime: anime), at: 0)
        }
        saveFavorites()
    }

    func removeFavorite(id: Int) {
        favorites.removeAll(where: { $0.id == id })
        saveFavorites()
    }

    func recordWatch(animeID: Int, title: String, animeURL: String?, posterURL: URL?, video: Video) {
        guard let episode = video.episodeNumber else { return }
        let entry = HistoryEntry(
            animeID: animeID,
            title: title,
            animeURL: animeURL,
            posterURL: posterURL?.absoluteString,
            episodeNumber: episode,
            videoID: video.videoID,
            updatedAt: Date()
        )
        history.removeAll(where: { $0.animeID == animeID })
        history.insert(entry, at: 0)
        if history.count > 40 {
            history = Array(history.prefix(40))
        }
        saveHistory()
    }

    func lastEpisode(for animeID: Int) -> HistoryEntry? {
        history.first(where: { $0.animeID == animeID })
    }

    func isEpisodeWatched(animeID: Int, episodeNumber: Int) -> Bool {
        guard let last = lastEpisode(for: animeID) else { return false }
        return episodeNumber <= last.episodeNumber
    }

    func clearHistory() {
        history = []
        saveHistory()
    }

    func removeHistory(animeID: Int) {
        history.removeAll(where: { $0.animeID == animeID })
        saveHistory()
    }

    func clearFavorites() {
        favorites = []
        saveFavorites()
    }

    private func load() {
        if let data = defaults.data(forKey: favoritesKey),
           let decoded = try? JSONDecoder().decode([StoredAnime].self, from: data) {
            favorites = decoded
        }
        if let data = defaults.data(forKey: historyKey),
           let decoded = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = decoded
        }
    }

    private func saveFavorites() {
        guard let data = try? JSONEncoder().encode(favorites) else { return }
        defaults.set(data, forKey: favoritesKey)
    }

    private func saveHistory() {
        guard let data = try? JSONEncoder().encode(history) else { return }
        defaults.set(data, forKey: historyKey)
    }
}

struct StoredAnime: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let animeURL: String?
    let posterURL: String?
    let year: Int?
    let typeName: String?
    let rating: Double?

    init(anime: Anime) {
        id = anime.id
        title = anime.title
        animeURL = anime.animeURL
        posterURL = anime.poster?.cardURL?.absoluteString
        year = anime.year
        typeName = anime.typeName
        rating = anime.rating?.average
    }

    var posterRemoteURL: URL? {
        guard let posterURL else { return nil }
        return URL(string: posterURL)
    }
}

struct HistoryEntry: Codable, Identifiable, Hashable {
    let animeID: Int
    let title: String
    let animeURL: String?
    let posterURL: String?
    let episodeNumber: Int
    let videoID: Int
    let updatedAt: Date

    var id: String { "\(animeID)-\(videoID)-\(updatedAt.timeIntervalSince1970)" }

    var posterRemoteURL: URL? {
        guard let posterURL else { return nil }
        return URL(string: posterURL)
    }
}
