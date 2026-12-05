import Foundation
import Combine

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favorites: [StoredAnime] = []
    @Published private(set) var history: [HistoryEntry] = []
    /// Несинхронизированные изменения избранного: `true` — добавить, `false` — удалить.
    @Published private(set) var pendingFavoriteChanges: [Int: Bool] = [:]
    /// Был ли хотя бы один успешный обмен избранным с аккаунтом.
    @Published private(set) var hasSyncedFavorites = false

    private let defaults: UserDefaults
    private let favoritesKey = "yummyani.favorites.v1"
    private let historyKey = "yummyani.history.v1"
    private let pendingKey = "yummyani.favorites.pending.v1"
    private let syncedKey = "yummyani.favorites.synced.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()

        hasSyncedFavorites = defaults.bool(forKey: syncedKey)
        if let data = defaults.data(forKey: pendingKey),
           let decoded = try? JSONDecoder().decode([String: Bool].self, from: data) {
            var pending: [Int: Bool] = [:]
            for (key, value) in decoded {
                if let id = Int(key) {
                    pending[id] = value
                }
            }
            pendingFavoriteChanges = pending
        }
    }

    var favoritesDirty: Bool {
        !pendingFavoriteChanges.isEmpty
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

    /// Переключает избранное и возвращает новое состояние.
    @discardableResult
    func toggleFavorite(_ anime: Anime) -> Bool {
        if let index = favorites.firstIndex(where: { $0.id == anime.id }) {
            favorites.remove(at: index)
            setPending(anime.id, isFavorite: false)
            saveFavorites()
            return false
        }
        favorites.insert(StoredAnime(anime: anime), at: 0)
        setPending(anime.id, isFavorite: true)
        saveFavorites()
        return true
    }

    func removeFavorite(id: Int) {
        favorites.removeAll(where: { $0.id == id })
        setPending(id, isFavorite: false)
        saveFavorites()
    }

    /// Заменяет локальный список избранного данными сервера.
    func replaceFavorites(_ items: [StoredAnime]) {
        var seen = Set<Int>()
        favorites = items.filter { seen.insert($0.id).inserted }
        saveFavorites()
    }

    /// Сервер принял все накопленные изменения.
    func markFavoritesSynced() {
        pendingFavoriteChanges = [:]
        hasSyncedFavorites = true
        defaults.set(true, forKey: syncedKey)
        savePending()
    }

    /// Сервер принял изменение одного тайтла.
    func markFavoriteSynced(id: Int) {
        pendingFavoriteChanges.removeValue(forKey: id)
        savePending()
    }

    func recordWatch(animeID: Int, title: String, animeURL: String?, posterURL: URL?, video: Video) {
        guard let episode = video.episodeNumber else { return }
        let previous = history.first(where: { $0.animeID == animeID })
        let sameVideo = previous?.videoID == video.videoID
        let entry = HistoryEntry(
            animeID: animeID,
            title: title,
            animeURL: animeURL,
            posterURL: posterURL?.absoluteString,
            episodeNumber: episode,
            videoID: video.videoID,
            updatedAt: Date(),
            position: sameVideo ? previous?.position : 0,
            duration: video.duration ?? (sameVideo ? previous?.duration : nil)
        )
        history.removeAll(where: { $0.animeID == animeID })
        history.insert(entry, at: 0)
        if history.count > 40 {
            history = Array(history.prefix(40))
        }
        saveHistory()
    }

    /// Сохраняет текущую позицию просмотра. Вызывается плеером не чаще
    /// нескольких раз в секунду, поэтому запись в UserDefaults остаётся дешёвой.
    func updateProgress(
        animeID: Int,
        title: String,
        animeURL: String?,
        posterURL: URL?,
        video: Video,
        position: Double,
        duration: Double?
    ) {
        guard position.isFinite, position >= 0, let episode = video.episodeNumber else { return }

        let seconds = max(0, Int(position.rounded()))
        let total: Int?
        if let duration, duration.isFinite, duration > 0 {
            total = Int(duration.rounded())
        } else {
            total = video.duration
        }

        let entry = HistoryEntry(
            animeID: animeID,
            title: title,
            animeURL: animeURL,
            posterURL: posterURL?.absoluteString,
            episodeNumber: episode,
            videoID: video.videoID,
            updatedAt: Date(),
            position: seconds,
            duration: total
        )

        if let index = history.firstIndex(where: { $0.animeID == animeID }) {
            history[index] = entry
            if index != 0 {
                history.remove(at: index)
                history.insert(entry, at: 0)
            }
        } else {
            history.insert(entry, at: 0)
        }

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
        for item in favorites {
            pendingFavoriteChanges[item.id] = false
        }
        favorites = []
        savePending()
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

    private func setPending(_ id: Int, isFavorite: Bool) {
        pendingFavoriteChanges[id] = isFavorite
        savePending()
    }

    private func savePending() {
        let encoded = Dictionary(uniqueKeysWithValues: pendingFavoriteChanges.map { (String($0.key), $0.value) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: pendingKey)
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

    init(
        id: Int,
        title: String,
        animeURL: String?,
        posterURL: String?,
        year: Int?,
        typeName: String?,
        rating: Double?
    ) {
        self.id = id
        self.title = title
        self.animeURL = animeURL
        self.posterURL = posterURL
        self.year = year
        self.typeName = typeName
        self.rating = rating
    }

    init(anime: Anime) {
        self.init(
            id: anime.id,
            title: anime.title,
            animeURL: anime.animeURL,
            posterURL: anime.poster?.cardURL?.absoluteString,
            year: anime.year,
            typeName: anime.typeName,
            rating: anime.rating?.average
        )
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
    var position: Int? = nil
    var duration: Int? = nil

    /// Стабильный идентификатор: позиция обновляется во время просмотра
    /// и не должна пересоздавать строку истории в SwiftUI.
    var id: String { "\(animeID)-\(videoID)" }

    var posterRemoteURL: URL? {
        guard let posterURL else { return nil }
        return URL(string: posterURL)
    }

    /// Позиция, с которой имеет смысл продолжить. Для почти досмотренной
    /// серии возвращаем nil, чтобы не открывать её на финальных секундах.
    var resumeSeconds: Int? {
        guard let position, position > 5 else { return nil }
        if let duration, duration > 0, position >= duration - 8 {
            return nil
        }
        return position
    }

    var isFinished: Bool {
        guard let position, let duration, duration > 0 else { return false }
        return position >= duration - 8
    }

    var progressFraction: Double {
        guard let position, let duration, duration > 0 else { return 0 }
        return min(1, max(0, Double(position) / Double(duration)))
    }
}
