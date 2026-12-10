import Foundation
import Combine
#if canImport(WidgetKit)
import WidgetKit
#endif

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var items: [StoredAnime] = []
    @Published private(set) var history: [HistoryEntry] = []
    @Published private(set) var watchedEpisodes: [Int: Set<Int>] = [:]
    @Published private(set) var cachedGenresByAnimeID: [Int: [StoredGenre]] = [:]
    @Published private(set) var pinnedDubbing: String?
    @Published private(set) var recentDubbing: String?
    @Published private(set) var preferredPlayer: String?
    /// Несинхронизированные изменения избранного: `true` — добавить, `false` — удалить.
    @Published private(set) var pendingFavoriteChanges: [Int: Bool] = [:]
    /// Несинхронизированные изменения статусных списков («Смотрю», «В планах» и др.).
    @Published private(set) var pendingListChanges: [Int: PendingListAction] = [:]
    /// Несинхронизированный прогресс серий (ключ — `videoID`).
    @Published private(set) var pendingWatchUpdates: [Int: PendingWatchPayload] = [:]
    /// Был ли хотя бы один успешный обмен списками с аккаунтом.
    @Published private(set) var hasSyncedFavorites = false

    private let defaults: UserDefaults
    private let libraryKey = "yummyani.library.v1"
    private let legacyFavoritesKey = "yummyani.favorites.v1"
    private let historyKey = "yummyani.history.v1"
    private let watchedKey = "yummyani.watchedEpisodes.v1"
    private let animeGenresKey = "yummyani.animeGenres.v1"
    private let pinnedDubbingKey = "yummyani.preferredDubbing.pinned.v1"
    private let recentDubbingKey = "yummyani.preferredDubbing.recent.v1"
    private let preferredPlayerKey = "yummyani.preferredPlayer.v1"
    private let pendingKey = "yummyani.favorites.pending.v1"
    private let pendingListKey = "yummyani.lists.pending.v1"
    private let pendingWatchesKey = "yummyani.watches.pending.v1"
    private let syncedKey = "yummyani.favorites.synced.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pinnedDubbing = defaults.string(forKey: pinnedDubbingKey)
        recentDubbing = defaults.string(forKey: recentDubbingKey)
        preferredPlayer = defaults.string(forKey: preferredPlayerKey)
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
        if let data = defaults.data(forKey: pendingListKey),
           let decoded = try? JSONDecoder().decode([String: PendingListAction].self, from: data) {
            var pending: [Int: PendingListAction] = [:]
            for (key, value) in decoded {
                if let id = Int(key) {
                    pending[id] = value
                }
            }
            pendingListChanges = pending
        }
        if let data = defaults.data(forKey: pendingWatchesKey),
           let decoded = try? JSONDecoder().decode([String: PendingWatchPayload].self, from: data) {
            var pending: [Int: PendingWatchPayload] = [:]
            for (key, value) in decoded {
                if let id = Int(key) {
                    pending[id] = value
                }
            }
            pendingWatchUpdates = pending
        }
        publishWidgetSnapshot(reloadTimelines: false)
    }

    var favorites: [StoredAnime] {
        items.filter(\.isFavorite)
    }

    var favoritesDirty: Bool {
        !pendingFavoriteChanges.isEmpty || !pendingListChanges.isEmpty
    }

    var pendingSyncCount: Int {
        Set(pendingFavoriteChanges.keys)
            .union(pendingListChanges.keys)
            .union(pendingWatchUpdates.keys)
            .count
    }

    var effectivePreferredDubbing: String? {
        pinnedDubbing ?? recentDubbing
    }

    func isPinnedDubbing(_ dubbing: String) -> Bool {
        guard let pinnedDubbing else { return false }
        let clean = VideoGrouping.cleanLabel(dubbing, removingPrefixes: ["Озвучка "])
        return pinnedDubbing.caseInsensitiveCompare(clean) == .orderedSame
    }

    func togglePinnedDubbing(_ dubbing: String) {
        let clean = VideoGrouping.cleanLabel(dubbing, removingPrefixes: ["Озвучка "])
        guard !clean.isEmpty else { return }
        if isPinnedDubbing(clean) {
            pinnedDubbing = nil
            defaults.removeObject(forKey: pinnedDubbingKey)
        } else {
            pinnedDubbing = clean
            recentDubbing = clean
            defaults.set(clean, forKey: pinnedDubbingKey)
            defaults.set(clean, forKey: recentDubbingKey)
        }
    }

    func rememberSelectedGroup(_ group: VideoGroup) {
        let cleanDub = group.cleanDubbing
        let cleanPl = group.cleanPlayer
        if recentDubbing != cleanDub {
            recentDubbing = cleanDub
            defaults.set(cleanDub, forKey: recentDubbingKey)
        }
        if preferredPlayer != cleanPl {
            preferredPlayer = cleanPl
            defaults.set(cleanPl, forKey: preferredPlayerKey)
        }
    }

    /// Подбирает вариант озвучки и плеера на основе закреплённой или последней
    /// выбранной студии пользователя.
    func preferredGroup(in groups: [VideoGroup]) -> VideoGroup? {
        guard !groups.isEmpty else { return nil }
        let dubbings = VideoGrouping.dubbings(from: groups)

        if let pinnedDubbing,
           let match = dubbings.first(where: { $0.displayName.caseInsensitiveCompare(pinnedDubbing) == .orderedSame }) {
            return VideoGrouping.preferredGroup(
                in: match,
                matchingEpisode: nil,
                preferredPlayer: preferredPlayer
            ) ?? match.groups.first
        }

        if let recentDubbing,
           let match = dubbings.first(where: { $0.displayName.caseInsensitiveCompare(recentDubbing) == .orderedSame }) {
            return VideoGrouping.preferredGroup(
                in: match,
                matchingEpisode: nil,
                preferredPlayer: preferredPlayer
            ) ?? match.groups.first
        }

        if let preferredPlayer,
           let byPlayer = groups.first(where: { $0.cleanPlayer.caseInsensitiveCompare(preferredPlayer) == .orderedSame }) {
            return byPlayer
        }

        return groups.first
    }

    var knownAnimeIDs: Set<Int> {
        var ids = Set(items.map(\.id))
        ids.formUnion(history.map(\.animeID))
        ids.formUnion(watchedEpisodes.keys)
        return ids
    }

    func rememberGenres(for anime: Anime) {
        let extracted = (anime.genres ?? []).compactMap(StoredGenre.init(genre:))
        guard !extracted.isEmpty else { return }
        if cachedGenresByAnimeID[anime.id] != extracted {
            cachedGenresByAnimeID[anime.id] = extracted
            saveCachedGenres()
        }
    }

    /// Локальный рейтинг жанров на основе списков («Любимое», «Просмотрено»,
    /// «Смотрю», «Запланировано») и истории просмотра.
    func topGenres(limit: Int = 5) -> [UserGenreStat] {
        var weights: [Int: Int] = [:]

        for item in items {
            let listWeight: Int
            if item.isFavorite {
                listWeight = 3
            } else {
                switch item.list {
                case .watched: listWeight = 3
                case .watching: listWeight = 2
                case .planned, .postponed: listWeight = 1
                case .dropped, nil: listWeight = 0
                }
            }
            if listWeight > 0 {
                weights[item.id] = max(weights[item.id] ?? 0, listWeight)
            }
        }

        for entry in history {
            if let existing = items.first(where: { $0.id == entry.animeID }),
               existing.list == .dropped && !existing.isFavorite {
                continue
            }
            weights[entry.animeID] = max(weights[entry.animeID] ?? 0, 2)
        }

        for animeID in watchedEpisodes.keys where weights[animeID] == nil {
            weights[animeID] = 2
        }

        var scores: [String: (title: String, genreID: Int?, count: Int)] = [:]
        for (animeID, weight) in weights {
            guard let genres = cachedGenresByAnimeID[animeID] else { continue }
            for genre in genres {
                let key = genre.slug
                let prev = scores[key]
                scores[key] = (
                    title: prev?.title ?? genre.title,
                    genreID: prev?.genreID ?? genre.genreID,
                    count: (prev?.count ?? 0) + weight
                )
            }
        }

        // Если списки ещё пусты, но пользователь уже открывал несколько карточек,
        // используем их жанры с минимальным весом как мягкий старт.
        if scores.isEmpty {
            for genres in cachedGenresByAnimeID.values {
                for genre in genres {
                    let key = genre.slug
                    let prev = scores[key]
                    scores[key] = (
                        title: prev?.title ?? genre.title,
                        genreID: prev?.genreID ?? genre.genreID,
                        count: (prev?.count ?? 0) + 1
                    )
                }
            }
        }

        let sorted = scores.map { slug, info in
            UserGenreStat(
                genreID: info.genreID,
                title: info.title,
                alias: slug,
                url: nil,
                count: info.count
            )
        }
        .sorted { lhs, rhs in
            if lhs.count == rhs.count {
                return lhs.title < rhs.title
            }
            return lhs.count > rhs.count
        }

        return Array(sorted.prefix(limit))
    }

    func items(in list: AnimeListKind) -> [StoredAnime] {
        items.filter { $0.list == list }
    }

    func listKind(for animeID: Int) -> AnimeListKind? {
        items.first(where: { $0.id == animeID })?.list
    }

    func isInLibrary(_ animeID: Int) -> Bool {
        items.contains(where: { $0.id == animeID && ($0.isFavorite || $0.list != nil) })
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
        items.first(where: { $0.id == animeID })?.isFavorite == true
    }

    /// Переключает «Любимое» (`is_fav`) и возвращает новое состояние.
    @discardableResult
    func toggleFavorite(_ anime: Anime) -> Bool {
        rememberGenres(for: anime)
        if let index = items.firstIndex(where: { $0.id == anime.id }) {
            let newValue = !items[index].isFavorite
            var updated = StoredAnime(
                anime: anime,
                list: items[index].list,
                isFavorite: newValue
            )
            if updated.list == nil && !updated.isFavorite {
                items.remove(at: index)
            } else {
                updated.list = items[index].list
                items[index] = updated
            }
            setPendingFavorite(anime.id, isFavorite: newValue)
            saveLibrary()
            return newValue
        }

        let created = StoredAnime(anime: anime, list: nil, isFavorite: true)
        items.insert(created, at: 0)
        setPendingFavorite(anime.id, isFavorite: true)
        saveLibrary()
        return true
    }

    @discardableResult
    func toggleFavorite(id: Int) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        let newValue = !items[index].isFavorite
        if !newValue && items[index].list == nil {
            items.remove(at: index)
        } else {
            items[index].isFavorite = newValue
        }
        setPendingFavorite(id, isFavorite: newValue)
        saveLibrary()
        return newValue
    }

    func setList(_ list: AnimeListKind?, for anime: Anime) {
        rememberGenres(for: anime)
        if let index = items.firstIndex(where: { $0.id == anime.id }) {
            let currentFavorite = items[index].isFavorite
            if list == nil && !currentFavorite {
                items.remove(at: index)
            } else {
                items[index] = StoredAnime(
                    anime: anime,
                    list: list,
                    isFavorite: currentFavorite
                )
            }
        } else if let list {
            items.insert(StoredAnime(anime: anime, list: list, isFavorite: false), at: 0)
        } else {
            return
        }

        setPendingList(anime.id, list: list)
        saveLibrary()
    }

    func setList(_ list: AnimeListKind?, forItemID id: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        if list == nil && !items[index].isFavorite {
            items.remove(at: index)
        } else {
            items[index].list = list
        }
        setPendingList(id, list: list)
        saveLibrary()
    }

    func removeFavorite(id: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        if items[index].list == nil {
            items.remove(at: index)
        } else {
            items[index].isFavorite = false
        }
        setPendingFavorite(id, isFavorite: false)
        saveLibrary()
    }

    func removeFromLibrary(id: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let hadFavorite = items[index].isFavorite
        let hadList = items[index].list != nil
        items.remove(at: index)
        if hadFavorite {
            setPendingFavorite(id, isFavorite: false)
        }
        if hadList {
            setPendingList(id, list: nil)
        }
        saveLibrary()
    }

    /// Заменяет локальную библиотеку данными сервера.
    func replaceLibrary(_ newItems: [StoredAnime]) {
        var seen = Set<Int>()
        items = newItems.filter { ($0.isFavorite || $0.list != nil) && seen.insert($0.id).inserted }
        saveLibrary()
    }

    /// Заменяет локальный список избранного данными сервера.
    func replaceFavorites(_ items: [StoredAnime]) {
        replaceLibrary(items)
    }

    /// Сервер принял все накопленные изменения.
    func markLibrarySynced() {
        pendingFavoriteChanges = [:]
        pendingListChanges = [:]
        hasSyncedFavorites = true
        defaults.set(true, forKey: syncedKey)
        savePending()
        savePendingLists()
    }

    /// Сервер принял изменение одного тайтла.
    func markFavoriteSynced(id: Int) {
        pendingFavoriteChanges.removeValue(forKey: id)
        savePending()
    }

    func markListSynced(id: Int) {
        pendingListChanges.removeValue(forKey: id)
        savePendingLists()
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
        markEpisodeWatched(animeID: animeID, episodeNumber: episode)
        saveHistory(reloadWidgets: false)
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
        markEpisodeWatched(animeID: animeID, episodeNumber: episode)
        saveHistory(reloadWidgets: false)
    }

    func lastEpisode(for animeID: Int) -> HistoryEntry? {
        history.first(where: { $0.animeID == animeID })
    }

    func isEpisodeWatched(animeID: Int, episodeNumber: Int) -> Bool {
        guard episodeNumber > 0 else { return false }
        return watchedEpisodes[animeID]?.contains(episodeNumber) ?? false
    }

    func clearHistory() {
        history = []
        watchedEpisodes = [:]
        saveHistory()
        saveWatchedEpisodes()
    }

    func removeHistory(animeID: Int) {
        history.removeAll(where: { $0.animeID == animeID })
        watchedEpisodes.removeValue(forKey: animeID)
        saveHistory()
        saveWatchedEpisodes()
    }

    /// Последние 8 локальных просмотров в формате `"video_id:end_time:date"` для `/video/last-watches`.
    var localWatchQueryStrings: [String] {
        continueWatching.prefix(8).map { entry in
            let time = max(0, entry.position ?? 0)
            let timestamp = Int(entry.updatedAt.timeIntervalSince1970)
            return "\(entry.videoID):\(time):\(timestamp)"
        }
    }

    @discardableResult
    func queueWatchSync(videoID: Int, position: Double, duration: Double?) -> PendingWatchPayload? {
        guard position.isFinite, position >= 0 else { return nil }
        let seconds = max(0, Int(position.rounded()))
        let total = duration.flatMap { value -> Int? in
            guard value.isFinite, value > 0 else { return nil }
            return Int(value.rounded())
        }
        let payload = PendingWatchPayload(
            videoID: videoID,
            time: seconds,
            duration: total,
            date: Int(Date().timeIntervalSince1970)
        )
        pendingWatchUpdates[videoID] = payload
        savePendingWatches()
        return payload
    }

    func markWatchSynced(videoID: Int, atDate date: Int) {
        guard pendingWatchUpdates[videoID]?.date == date else { return }
        pendingWatchUpdates.removeValue(forKey: videoID)
        savePendingWatches()
    }

    func mergeRemoteWatches(_ entries: [RemoteWatchEntry]) {
        guard !entries.isEmpty else { return }

        var watchedChanged = false
        var latestRemoteByAnime: [Int: HistoryEntry] = [:]

        for remote in entries {
            if let episode = remote.episodeNumber, episode > 0 {
                var set = watchedEpisodes[remote.animeID] ?? []
                if set.insert(episode).inserted {
                    watchedEpisodes[remote.animeID] = set
                    watchedChanged = true
                }
            }

            if let candidate = remote.toHistoryEntry() {
                if let existing = latestRemoteByAnime[candidate.animeID] {
                    if candidate.updatedAt > existing.updatedAt {
                        latestRemoteByAnime[candidate.animeID] = candidate
                    }
                } else {
                    latestRemoteByAnime[candidate.animeID] = candidate
                }
            }
        }

        var mergedByAnime: [Int: HistoryEntry] = [:]
        for local in history {
            mergedByAnime[local.animeID] = local
        }

        for (animeID, remoteEntry) in latestRemoteByAnime {
            if let localEntry = mergedByAnime[animeID] {
                if remoteEntry.updatedAt > localEntry.updatedAt {
                    var updated = remoteEntry
                    if updated.duration == nil {
                        updated.duration = localEntry.duration
                    }
                    mergedByAnime[animeID] = updated
                }
            } else {
                mergedByAnime[animeID] = remoteEntry
            }
        }

        history = Array(
            mergedByAnime.values
                .sorted(by: { $0.updatedAt > $1.updatedAt })
                .prefix(40)
        )

        if watchedChanged {
            saveWatchedEpisodes()
        }
        saveHistory(reloadWidgets: true)
    }

    func clearFavorites() {
        for item in items where item.isFavorite {
            pendingFavoriteChanges[item.id] = false
        }
        items = items.compactMap { item in
            guard item.list != nil else { return nil }
            var copy = item
            copy.isFavorite = false
            return copy
        }
        savePending()
        saveLibrary()
    }

    func clearList(_ list: AnimeListKind) {
        for item in items where item.list == list {
            pendingListChanges[item.id] = .remove
        }
        items = items.compactMap { item in
            guard item.list == list else { return item }
            guard item.isFavorite else { return nil }
            var copy = item
            copy.list = nil
            return copy
        }
        savePendingLists()
        saveLibrary()
    }

    func clearAllLibrary() {
        for item in items {
            if item.isFavorite {
                pendingFavoriteChanges[item.id] = false
            }
            if item.list != nil {
                pendingListChanges[item.id] = .remove
            }
        }
        items = []
        savePending()
        savePendingLists()
        saveLibrary()
    }

    private func load() {
        if let data = defaults.data(forKey: libraryKey),
           let decoded = try? JSONDecoder().decode([StoredAnime].self, from: data) {
            items = decoded
        } else if let data = defaults.data(forKey: legacyFavoritesKey),
                  let decoded = try? JSONDecoder().decode([StoredAnime].self, from: data) {
            items = decoded
            saveLibrary()
        }
        if let data = defaults.data(forKey: historyKey),
           let decoded = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = decoded
        }
        if let data = defaults.data(forKey: watchedKey),
           let decoded = try? JSONDecoder().decode([String: [Int]].self, from: data) {
            var loaded: [Int: Set<Int>] = [:]
            for (key, episodes) in decoded {
                if let id = Int(key) {
                    loaded[id] = Set(episodes.filter { $0 > 0 })
                }
            }
            watchedEpisodes = loaded
        } else if !history.isEmpty {
            for entry in history where entry.episodeNumber > 0 {
                watchedEpisodes[entry.animeID] = Set(1...entry.episodeNumber)
            }
            if !watchedEpisodes.isEmpty {
                saveWatchedEpisodes()
            }
        }

        if let data = defaults.data(forKey: animeGenresKey),
           let decoded = try? JSONDecoder().decode([String: [StoredGenre]].self, from: data) {
            var loaded: [Int: [StoredGenre]] = [:]
            for (key, genres) in decoded {
                if let id = Int(key), !genres.isEmpty {
                    loaded[id] = genres
                }
            }
            cachedGenresByAnimeID = loaded
        }
    }

    private func saveCachedGenres() {
        let encoded = Dictionary(uniqueKeysWithValues: cachedGenresByAnimeID.map { (String($0.key), $0.value) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: animeGenresKey)
    }

    private func markEpisodeWatched(animeID: Int, episodeNumber: Int) {
        guard episodeNumber > 0 else { return }
        var set = watchedEpisodes[animeID] ?? []
        guard set.insert(episodeNumber).inserted else { return }
        watchedEpisodes[animeID] = set
        saveWatchedEpisodes()
    }

    private func saveWatchedEpisodes() {
        let encoded = Dictionary(uniqueKeysWithValues: watchedEpisodes.map { (String($0.key), Array($0.value).sorted()) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: watchedKey)
    }

    private func setPendingFavorite(_ id: Int, isFavorite: Bool) {
        pendingFavoriteChanges[id] = isFavorite
        savePending()
    }

    private func setPendingList(_ id: Int, list: AnimeListKind?) {
        pendingListChanges[id] = list.map { .set($0) } ?? .remove
        savePendingLists()
    }

    private func savePending() {
        let encoded = Dictionary(uniqueKeysWithValues: pendingFavoriteChanges.map { (String($0.key), $0.value) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: pendingKey)
    }

    private func savePendingLists() {
        let encoded = Dictionary(uniqueKeysWithValues: pendingListChanges.map { (String($0.key), $0.value) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: pendingListKey)
    }

    private func savePendingWatches() {
        let encoded = Dictionary(uniqueKeysWithValues: pendingWatchUpdates.map { (String($0.key), $0.value) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: pendingWatchesKey)
    }

    func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: "ContinueWatchingWidget")
        #endif
    }

    private func saveLibrary() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: libraryKey)
        publishWidgetSnapshot(reloadTimelines: true)
    }

    private func saveHistory(reloadWidgets: Bool = true) {
        guard let data = try? JSONEncoder().encode(history) else { return }
        defaults.set(data, forKey: historyKey)
        publishWidgetSnapshot(reloadTimelines: reloadWidgets)
    }

    private func publishWidgetSnapshot(reloadTimelines: Bool) {
        let continueItems = continueWatching.prefix(4).map { entry in
            let timeText = entry.resumeSeconds.flatMap(Formatters.playbackTime)
            let subtitle: String
            if let timeText {
                subtitle = "Серия \(entry.episodeNumber) · с \(timeText)"
            } else if entry.isFinished {
                subtitle = "Серия \(entry.episodeNumber) · просмотрено"
            } else {
                subtitle = "Серия \(entry.episodeNumber)"
            }
            return WidgetAnimeItem(
                id: entry.animeID,
                title: entry.title,
                subtitle: subtitle,
                posterURL: entry.posterURL,
                episodeNumber: entry.episodeNumber,
                progressFraction: entry.progressFraction > 0 ? entry.progressFraction : nil,
                resumeLabel: timeText,
                listTitle: listKind(for: entry.animeID)?.shortTitle,
                ratingText: nil
            )
        }

        let watchingItems = items(in: .watching).prefix(6).map { item in
            var parts: [String] = []
            if let year = item.year, year > 0 { parts.append(String(year)) }
            if let type = item.typeName, !type.isEmpty { parts.append(type) }
            return WidgetAnimeItem(
                id: item.id,
                title: item.title,
                subtitle: parts.isEmpty ? "Смотрю" : parts.joined(separator: " · "),
                posterURL: item.posterURL,
                episodeNumber: nil,
                progressFraction: nil,
                resumeLabel: nil,
                listTitle: item.list?.shortTitle,
                ratingText: Formatters.rating(item.rating)
            )
        }

        let snapshot = WidgetLibrarySnapshot(
            updatedAt: Date(),
            continueWatching: continueItems,
            watching: watchingItems,
            favoritesCount: favorites.count,
            totalListsCount: items.count
        )
        SharedAppGroup.saveSnapshot(snapshot)

        if reloadTimelines {
            self.reloadWidgets()
        }
    }
}

enum PendingListAction: Codable, Equatable {
    case set(AnimeListKind)
    case remove
}

struct PendingWatchPayload: Codable, Equatable {
    let videoID: Int
    let time: Int
    let duration: Int?
    let date: Int
}

struct StoredGenre: Codable, Hashable {
    let title: String
    let slug: String
    let genreID: Int?

    init?(genre: Genre) {
        let rawSlug = genre.alias?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? genre.url?.split(separator: "/").last.map(String.init)
            ?? ""
        guard !rawSlug.isEmpty else { return nil }
        self.title = genre.title
        self.slug = rawSlug
        self.genreID = genre.genreID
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
    var list: AnimeListKind?
    var isFavorite: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case animeURL
        case posterURL
        case year
        case typeName
        case rating
        case list
        case isFavorite
    }

    init(
        id: Int,
        title: String,
        animeURL: String?,
        posterURL: String?,
        year: Int?,
        typeName: String?,
        rating: Double?,
        list: AnimeListKind? = nil,
        isFavorite: Bool = true
    ) {
        self.id = id
        self.title = title
        self.animeURL = animeURL
        self.posterURL = posterURL
        self.year = year
        self.typeName = typeName
        self.rating = rating
        self.list = list
        self.isFavorite = isFavorite
    }

    init(anime: Anime, list: AnimeListKind? = nil, isFavorite: Bool = true) {
        self.init(
            id: anime.id,
            title: anime.title,
            animeURL: anime.animeURL,
            posterURL: anime.poster?.cardURL?.absoluteString,
            year: anime.year,
            typeName: anime.typeName,
            rating: anime.rating?.average,
            list: list,
            isFavorite: isFavorite
        )
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        animeURL = try container.decodeIfPresent(String.self, forKey: .animeURL)
        posterURL = try container.decodeIfPresent(String.self, forKey: .posterURL)
        year = try container.decodeIfPresent(Int.self, forKey: .year)
        typeName = try container.decodeIfPresent(String.self, forKey: .typeName)
        rating = try container.decodeIfPresent(Double.self, forKey: .rating)
        list = try container.decodeIfPresent(AnimeListKind.self, forKey: .list)
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? true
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
