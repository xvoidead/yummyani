import Foundation
import Combine

@MainActor
final class AnimeDetailLoaderViewModel: ObservableObject {
    @Published private(set) var anime: Anime?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let api = APIClient.shared
    private var loadedID: Int?

    func loadIfNeeded(animeID: Int) async {
        guard loadedID != animeID else { return }
        loadedID = animeID
        await load(animeID: animeID)
    }

    func load(animeID: Int) async {
        isLoading = true
        errorMessage = nil
        do {
            anime = try await api.anime(id: animeID)
        } catch is CancellationError {
            // Отмена — не ошибка.
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }
}
