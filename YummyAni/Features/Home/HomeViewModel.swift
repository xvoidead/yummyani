import Foundation
import Combine

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var trending: [Anime] = []
    @Published private(set) var ongoing: [Anime] = []
    @Published private(set) var fresh: [Anime] = []
    @Published private(set) var featured: Anime?
    @Published private(set) var favoriteGenres: [UserGenreStat] = []
    @Published private(set) var selectedGenre: UserGenreStat?
    @Published private(set) var genreRecommendations: [Anime] = []
    @Published private(set) var isLoadingRecommendations = false
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let api = APIClient.shared
    private var didLoad = false
    private var cachedRecommendationsBySlug: [String: [Anime]] = [:]
    private var lastRecommendationSignature: String?

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    func loadIfNeeded() async {
        guard !didLoad else { return }
        didLoad = true
        await load()
    }

    func refresh() async {
        await load()
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        async let topResult = fetch(AnimeQuery(sort: .rating, limit: 20))
        async let ongoingResult = fetch(AnimeQuery(statuses: ["ongoing"], sort: .views, limit: 20))
        async let freshResult = fetch(
            AnimeQuery(
                statuses: ["released", "ongoing"],
                fromYear: currentYear,
                sort: .id,
                limit: 20
            )
        )

        let (top, ongoingItems, freshItems) = await (topResult, ongoingResult, freshResult)

        var failures: [Error] = []

        switch top {
        case .success(let items):
            trending = items
        case .failure(let error):
            failures.append(error)
        }

        switch ongoingItems {
        case .success(let items):
            ongoing = items
        case .failure(let error):
            failures.append(error)
        }

        switch freshItems {
        case .success(let items):
            fresh = items
        case .failure(let error):
            failures.append(error)
        }

        if featured == nil {
            featured = trending.first ?? ongoing.first ?? fresh.first
        } else if let featured, !trending.contains(where: { $0.id == featured.id }) {
            self.featured = trending.first ?? ongoing.first ?? fresh.first
        }

        if trending.isEmpty && ongoing.isEmpty && fresh.isEmpty {
            errorMessage = (failures.first as? APIError)?.errorDescription
                ?? failures.first?.localizedDescription
                ?? "Не удалось загрузить главную страницу."
        }

        isLoading = false
    }

    func loadPersonalRecommendations(
        library: LibraryStore,
        userID: Int?,
        force: Bool = false
    ) async {
        let signature = "\(userID ?? -1)|\(library.items.count)|\(library.history.count)|\(library.cachedGenresByAnimeID.count)"
        if !force, signature == lastRecommendationSignature, !favoriteGenres.isEmpty {
            return
        }
        lastRecommendationSignature = signature

        var remoteStats: [UserGenreStat] = []
        if let userID {
            remoteStats = (try? await api.userGenreStats(userID: userID)) ?? []
        }

        var localStats = library.topGenres(limit: 6)

        if remoteStats.isEmpty && localStats.isEmpty && !library.items.isEmpty {
            await backfillGenresIfNeeded(library: library)
            localStats = library.topGenres(limit: 6)
        }

        let ranked = Self.mergeGenreStats(remote: remoteStats, local: localStats, limit: 3)
        favoriteGenres = ranked

        guard !ranked.isEmpty else {
            selectedGenre = nil
            genreRecommendations = []
            return
        }

        let target: UserGenreStat
        if let current = selectedGenre,
           let matching = ranked.first(where: { $0.id == current.id }) {
            target = matching
        } else {
            target = ranked[0]
        }
        selectedGenre = target

        await fetchRecommendations(
            for: target,
            knownIDs: library.knownAnimeIDs,
            force: force
        )
    }

    func selectRecommendedGenre(_ genre: UserGenreStat, knownIDs: Set<Int>) async {
        selectedGenre = genre
        if let slug = genre.genreSlug, let cached = cachedRecommendationsBySlug[slug] {
            let filtered = cached.filter { !knownIDs.contains($0.id) }
            if !filtered.isEmpty {
                genreRecommendations = Array(filtered.prefix(20))
                return
            }
        }
        await fetchRecommendations(for: genre, knownIDs: knownIDs, force: false)
    }

    private func fetchRecommendations(
        for genre: UserGenreStat,
        knownIDs: Set<Int>,
        force: Bool
    ) async {
        guard let slug = genre.genreSlug else {
            genreRecommendations = []
            return
        }

        if !force, let cached = cachedRecommendationsBySlug[slug] {
            let filtered = cached.filter { !knownIDs.contains($0.id) }
            if !filtered.isEmpty {
                genreRecommendations = Array(filtered.prefix(20))
                return
            }
        }

        isLoadingRecommendations = true
        defer { isLoadingRecommendations = false }

        do {
            var pool = try await api.anime(
                query: AnimeQuery(
                    genres: [slug],
                    minRating: 6.5,
                    sort: .rating,
                    limit: 36
                )
            )
            var freshItems = pool.filter { !knownIDs.contains($0.id) }

            if freshItems.count < 8 {
                let fallback = try await api.anime(
                    query: AnimeQuery(
                        genres: [slug],
                        sort: .views,
                        limit: 36
                    )
                )
                var seen = Set(pool.map(\.id))
                for item in fallback where seen.insert(item.id).inserted {
                    pool.append(item)
                }
                freshItems = pool.filter { !knownIDs.contains($0.id) }
            }

            cachedRecommendationsBySlug[slug] = pool
            if selectedGenre?.id == genre.id {
                genreRecommendations = Array(freshItems.prefix(20))
            }
        } catch is CancellationError {
            return
        } catch {
            if selectedGenre?.id == genre.id {
                genreRecommendations = []
            }
        }
    }

    private func backfillGenresIfNeeded(library: LibraryStore) async {
        let candidates = library.items
            .filter { $0.list != .dropped || $0.isFavorite }
            .prefix(4)
            .map(\.id)

        guard !candidates.isEmpty else { return }

        await withTaskGroup(of: Anime?.self) { group in
            for id in candidates {
                group.addTask { [api] in
                    try? await api.anime(id: id)
                }
            }
            for await loaded in group {
                if let loaded {
                    library.rememberGenres(for: loaded)
                }
            }
        }
    }

    private static func mergeGenreStats(
        remote: [UserGenreStat],
        local: [UserGenreStat],
        limit: Int
    ) -> [UserGenreStat] {
        let validRemote = remote.filter { $0.genreSlug != nil && $0.count > 0 }
        let validLocal = local.filter { $0.genreSlug != nil && $0.count > 0 }

        var bySlug: [String: UserGenreStat] = [:]
        var order: [String] = []

        for stat in validRemote.sorted(by: { $0.count > $1.count }) {
            guard let slug = stat.genreSlug?.lowercased() else { continue }
            if bySlug[slug] == nil {
                order.append(slug)
                bySlug[slug] = stat
            }
        }

        for stat in validLocal {
            guard let slug = stat.genreSlug?.lowercased() else { continue }
            if let existing = bySlug[slug] {
                bySlug[slug] = UserGenreStat(
                    genreID: existing.genreID ?? stat.genreID,
                    title: existing.title,
                    alias: existing.alias ?? stat.alias,
                    url: existing.url ?? stat.url,
                    count: existing.count + stat.count
                )
            } else {
                order.append(slug)
                bySlug[slug] = stat
            }
        }

        let merged = order.compactMap { bySlug[$0] }.sorted { lhs, rhs in
            if lhs.count == rhs.count {
                return lhs.title < rhs.title
            }
            return lhs.count > rhs.count
        }
        return Array(merged.prefix(limit))
    }

    private func fetch(_ query: AnimeQuery) async -> Result<[Anime], Error> {
        do {
            return .success(try await api.anime(query: query))
        } catch is CancellationError {
            return .failure(APIError.cancelled)
        } catch {
            return .failure(error)
        }
    }
}
