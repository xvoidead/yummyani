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

    var dubbings: [DubbingOption] {
        VideoGrouping.dubbings(from: groups)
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

    func loadIfNeeded(
        preferredVideoID: Int? = nil,
        preferredGroupSelector: (([VideoGroup]) -> VideoGroup?)? = nil
    ) async {
        guard !didLoad else { return }
        didLoad = true
        await loadAll(
            preferredVideoID: preferredVideoID,
            preferredGroupSelector: preferredGroupSelector
        )
    }

    func refresh(
        preferredVideoID: Int? = nil,
        preferredGroupSelector: (([VideoGroup]) -> VideoGroup?)? = nil
    ) async {
        didLoad = true
        await loadAll(
            preferredVideoID: preferredVideoID,
            preferredGroupSelector: preferredGroupSelector
        )
    }

    private func loadAll(
        preferredVideoID: Int?,
        preferredGroupSelector: (([VideoGroup]) -> VideoGroup?)? = nil
    ) async {
        async let details: Void = loadDetails()
        async let videosTask: Void = loadVideos(
            preferredVideoID: preferredVideoID,
            preferredGroupSelector: preferredGroupSelector
        )
        async let recs: Void = loadRecommendations()
        _ = await (details, videosTask, recs)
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

    func loadVideos(
        preferredVideoID: Int? = nil,
        preferredGroupSelector: (([VideoGroup]) -> VideoGroup?)? = nil
    ) async {
        isLoadingVideos = true
        videosError = nil
        do {
            let loaded = try await APIClient.shared.videos(animeID: anime.id)
            videos = loaded
            let grouped = VideoGrouping.groups(from: loaded)
            if selectedGroupID == nil || !grouped.contains(where: { $0.id == selectedGroupID }) {
                if let preferredVideoID,
                   let preferredGroup = VideoGrouping.group(containing: preferredVideoID, in: grouped) {
                    selectedGroupID = preferredGroup.id
                } else if let defaultGroup = preferredGroupSelector?(grouped) {
                    selectedGroupID = defaultGroup.id
                } else {
                    selectedGroupID = grouped.first?.id
                }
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

    func syncSelectedGroup(forVideoID videoID: Int) {
        if let match = VideoGrouping.group(containing: videoID, in: groups) {
            selectedGroupID = match.id
        }
    }
}
