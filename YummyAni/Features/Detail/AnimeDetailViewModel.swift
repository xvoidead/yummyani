import Foundation
import Combine
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@MainActor
final class AnimeDetailViewModel: ObservableObject {
    @Published private(set) var anime: Anime
    @Published private(set) var videos: [Video] = []
    @Published private(set) var recommendations: [Anime] = []
    @Published private(set) var isLoadingDetails = false
    @Published private(set) var isLoadingVideos = false
    @Published private(set) var isLoadingRecommendations = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var videosError: String?
    @Published var selectedGroupID: String?

    private let api = APIClient.shared
    private var didLoad = false

    init(anime: Anime) {
        self.anime = anime
    }

    var groups: [VideoGroup] {
        VideoGrouping.groups(from: videos)
    }

    var selectedGroup: VideoGroup? {
        let allGroups = groups
        if let selectedGroupID, let match = allGroups.first(where: { $0.id == selectedGroupID }) {
            return match
        }
        return allGroups.first
    }

    var episodesCount: Int? {
        if let count = anime.episodes?.count, count > 0 {
            return count
        }
        if !videos.isEmpty {
            return videos.count
        }
        return nil
    }

    func loadIfNeeded() async {
        guard !didLoad else { return }
        didLoad = true
        await loadDetails()
        await loadVideos()
        await loadRecommendations()
    }

    func refresh() async {
        didLoad = true
        await loadDetails()
        await loadVideos()
        await loadRecommendations()
    }

    func retryVideos() async {
        await loadVideos()
    }

    func loadDetails() async {
        isLoadingDetails = true
        errorMessage = nil
        do {
            anime = try await api.anime(id: anime.id)
        } catch {
            if anime.description == nil && anime.genres == nil {
                errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
            }
        }
        isLoadingDetails = false
    }

    func loadVideos() async {
        isLoadingVideos = true
        videosError = nil
        do {
            let loaded = try await APIClient.shared.videos(animeID: anime.id)
            videos = loaded
            if selectedGroupID == nil || !VideoGrouping.groups(from: loaded).contains(where: { $0.id == selectedGroupID }) {
                selectedGroupID = VideoGrouping.groups(from: loaded).first?.id
            }
        } catch is CancellationError {
            // Ничего не показываем: экран могли просто закрыть.
        } catch {
            videosError = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
        isLoadingVideos = false
    }

    func loadRecommendations() async {
        isLoadingRecommendations = true
        do {
            let loaded = try await api.recommendations(animeID: anime.id)
            recommendations = loaded.filter { $0.id != anime.id }
        } catch {
            recommendations = []
        }
        isLoadingRecommendations = false
    }

    func selectGroup(_ group: VideoGroup) {
        selectedGroupID = group.id
    }
}
