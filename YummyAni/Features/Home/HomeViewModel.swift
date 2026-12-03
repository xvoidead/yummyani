import Foundation
import Combine

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var trending: [Anime] = []
    @Published private(set) var ongoing: [Anime] = []
    @Published private(set) var fresh: [Anime] = []
    @Published private(set) var featured: Anime?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let api = APIClient.shared
    private var didLoad = false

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
