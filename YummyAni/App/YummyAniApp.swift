import Foundation
import SwiftUI
import UIKit

@main
struct YummyAniApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var account = AccountStore()
    @StateObject private var deepLinkRouter = DeepLinkRouter()
    @StateObject private var navigation = AppNavigation()
    @StateObject private var playback = PlaybackCoordinator()

    init() {
        Self.configureURLCache()
        Self.configureAppearance()
        // Заранее компилируем правила блокировки рекламы для веб-плеера,
        // чтобы к моменту открытия серии они уже были готовы.
        AdBlocker.prepare()
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(library)
                .environmentObject(account)
                .environmentObject(deepLinkRouter)
                .environmentObject(navigation)
                .environmentObject(playback)
                .preferredColorScheme(.dark)
                .tint(Theme.brand)
                .onOpenURL { url in
                    deepLinkRouter.handle(url)
                }
        }
    }

    private static func configureURLCache() {
        URLCache.shared = URLCache(
            memoryCapacity: 80 * 1024 * 1024,
            diskCapacity: 400 * 1024 * 1024,
            diskPath: "yummyani-images"
        )
    }

    private static func configureAppearance() {
        let navigationAppearance = UINavigationBarAppearance()
        navigationAppearance.configureWithOpaqueBackground()
        navigationAppearance.backgroundColor = UIColor(Theme.background)
        navigationAppearance.shadowColor = UIColor(Theme.stroke)
        navigationAppearance.titleTextAttributes = [
            .foregroundColor: UIColor(Theme.textPrimary),
            .font: UIFont.app(17, weight: .semibold)
        ]
        navigationAppearance.largeTitleTextAttributes = [
            .foregroundColor: UIColor(Theme.textPrimary),
            .font: UIFont.app(30, weight: .bold)
        ]

        UINavigationBar.appearance().standardAppearance = navigationAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navigationAppearance
        UINavigationBar.appearance().compactAppearance = navigationAppearance
        UINavigationBar.appearance().tintColor = UIColor(Theme.textPrimary)

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = UIColor(Theme.background)
        tabAppearance.shadowColor = UIColor(Theme.stroke)

        let itemAppearance = UITabBarItemAppearance()
        itemAppearance.normal.iconColor = UIColor(Theme.textTertiary)
        itemAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor(Theme.textTertiary),
            .font: UIFont.app(10, weight: .semibold)
        ]
        itemAppearance.selected.iconColor = UIColor(Theme.brand)
        itemAppearance.selected.titleTextAttributes = [
            .foregroundColor: UIColor(Theme.brand),
            .font: UIFont.app(10, weight: .bold)
        ]

        tabAppearance.stackedLayoutAppearance = itemAppearance
        tabAppearance.inlineLayoutAppearance = itemAppearance
        tabAppearance.compactInlineLayoutAppearance = itemAppearance

        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance
        UITabBar.appearance().unselectedItemTintColor = UIColor(Theme.textTertiary)

        UISearchBar.appearance().tintColor = UIColor(Theme.brand)
        UITextField.appearance(whenContainedInInstancesOf: [UISearchBar.self]).font = UIFont.app(14)
    }
}
