import Foundation
import Combine

@MainActor
final class AppNavigation: ObservableObject {
    @Published var selectedTab = 0
    @Published var catalogSearchTrigger = 0
    @Published var pendingGenreHref: String?

    func openCatalogSearch() {
        selectedTab = 1
        catalogSearchTrigger += 1
    }

    func openCatalog(genreHref: String) {
        pendingGenreHref = genreHref
        selectedTab = 1
    }
}
