import Foundation
import Combine
import SwiftUI

enum AppRoute: Hashable {
    case anime(Anime)
    case animeID(id: Int, title: String)
}

@MainActor
final class AppNavigation: ObservableObject {
    @Published var selectedTab = 0
    @Published var catalogSearchTrigger = 0
    @Published var pendingGenreHref: String?

    @Published var homePath = NavigationPath()
    @Published var catalogPath = NavigationPath()
    @Published var schedulePath = NavigationPath()
    @Published var libraryPath = NavigationPath()

    var isTabBarHidden: Bool {
        switch selectedTab {
        case 0: return !homePath.isEmpty
        case 1: return !catalogPath.isEmpty
        case 2: return !schedulePath.isEmpty
        case 3: return !libraryPath.isEmpty
        default: return false
        }
    }

    func selectTab(_ tab: Int) {
        if selectedTab == tab {
            popToRoot(tab: tab)
        } else {
            selectedTab = tab
        }
    }

    func popToRoot(tab: Int) {
        switch tab {
        case 0: homePath = NavigationPath()
        case 1: catalogPath = NavigationPath()
        case 2: schedulePath = NavigationPath()
        case 3: libraryPath = NavigationPath()
        default: break
        }
    }

    func openCatalogSearch() {
        catalogPath = NavigationPath()
        selectedTab = 1
        catalogSearchTrigger += 1
    }

    func openCatalog(genreHref: String) {
        pendingGenreHref = genreHref
        catalogPath = NavigationPath()
        selectedTab = 1
    }
}
