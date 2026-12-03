import Foundation
import Combine

@MainActor
final class CatalogViewModel: ObservableObject {
    @Published var searchText = ""
    @Published var filters = CatalogFilters()
    @Published private(set) var items: [Anime] = []
    @Published private(set) var genreCatalog: GenreCatalog?
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var hasMore = true

    private let api = APIClient.shared
    private let pageSize = 24
    private var offset = 0
    private var didLoad = false
    private var searchTask: Task<Void, Never>?
    private var reloadGeneration = 0

    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isEmpty: Bool {
        !isLoading && items.isEmpty
    }

    var genreGroups: [GenreGroup] {
        genreCatalog?.groups.sorted(by: { $0.id < $1.id }) ?? []
    }

    func genres(in group: GenreGroup) -> [GenreFilter] {
        genreCatalog?.genres.filter { $0.groupID == group.id } ?? []
    }

    func loadIfNeeded() async {
        guard !didLoad else { return }
        didLoad = true

        Task { await loadGenresIfNeeded() }
        await reload()
    }

    func loadGenresIfNeeded() async {
        guard genreCatalog == nil else { return }
        do {
            genreCatalog = try await api.genres()
        } catch {
            // Жанры не критичны для отображения каталога.
        }
    }

    func reload() async {
        reloadGeneration += 1
        let generation = reloadGeneration
        isLoading = true
        errorMessage = nil

        do {
            let page = try await api.anime(query: makeQuery(offset: 0))
            guard generation == reloadGeneration else { return }
            items = page
            offset = page.count
            hasMore = page.count >= pageSize
        } catch is CancellationError {
            guard generation == reloadGeneration else { return }
        } catch {
            guard generation == reloadGeneration else { return }
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }

        if generation == reloadGeneration {
            isLoading = false
        }
    }

    func loadMore() async {
        guard !isLoading, !isLoadingMore, hasMore else { return }

        isLoadingMore = true
        let generation = reloadGeneration

        do {
            let next = try await api.anime(query: makeQuery(offset: offset))
            guard generation == reloadGeneration else { return }

            let existingIDs = Set(items.map(\.id))
            let newItems = next.filter { !existingIDs.contains($0.id) }
            items.append(contentsOf: newItems)
            offset += next.count
            hasMore = next.count >= pageSize && !newItems.isEmpty
        } catch {
            guard generation == reloadGeneration else { return }
            if items.isEmpty {
                errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            }
        }

        if generation == reloadGeneration {
            isLoadingMore = false
        }
    }

    func searchTextChanged() {
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled else { return }
            await self?.reload()
        }
    }

    func searchNow() {
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            await self?.reload()
        }
    }

    func applyFilters() {
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            await self?.reload()
        }
    }

    func resetFilters() {
        filters = CatalogFilters()
        applyFilters()
    }

    private func makeQuery(offset: Int) -> AnimeQuery {
        var query = AnimeQuery()
        query.search = searchText
        query.genres = filters.genres.sorted()
        query.types = filters.types.map(\.rawValue).sorted()
        query.statuses = filters.status.map { [$0.rawValue] } ?? []
        query.fromYear = filters.fromYear
        query.toYear = filters.toYear
        query.sort = filters.sort
        query.sortForward = filters.sortForward
        query.limit = pageSize
        query.offset = offset
        return query
    }
}
