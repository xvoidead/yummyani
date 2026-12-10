import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var deepLinkRouter: DeepLinkRouter
    @EnvironmentObject private var navigation: AppNavigation
    @EnvironmentObject private var playback: PlaybackCoordinator
    @State private var showAccount = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $navigation.selectedTab) {
            HomeView(
                onAccountTap: { showAccount = true },
                onSearchTap: { navigation.openCatalogSearch() }
            )
            .tabItem {
                Label("Главная", systemImage: "house.fill")
            }
            .tag(0)

            CatalogView()
                .tabItem {
                    Label("Каталог", systemImage: "square.grid.2x2.fill")
                }
                .tag(1)

            ScheduleView()
                .tabItem {
                    Label("Расписание", systemImage: "calendar")
                }
                .tag(2)

            LibraryView(onAccountTap: { showAccount = true })
                .tabItem {
                    Label("Моё", systemImage: "bookmark.fill")
                }
                .tag(3)
            }
            .fullScreenCover(item: $playback.fullscreen) { request in
                PlayerView(
                    anime: request.anime,
                    videos: request.videos,
                    initialVideoID: request.videoID,
                    initialResume: (videoID: request.videoID, seconds: request.position),
                    ambientColor: request.ambientColor
                )
            }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                if !navigation.isTabBarHidden {
                    FloatingTabBar()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: navigation.isTabBarHidden)
        .sheet(isPresented: $showAccount) {
            AccountSheet()
        }
        .overlay(alignment: .bottomTrailing) {
            if let mini = playback.mini {
                MiniPlayerView(session: mini)
                    .padding(.trailing, 16)
                    .padding(.bottom, navigation.isTabBarHidden ? 16 : 92)
                    .transition(.scale(scale: 0.82, anchor: .bottomTrailing).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: playback.mini?.id)
        .fullScreenCover(item: $deepLinkRouter.target) { target in
            DeepLinkAnimeView(animeID: target.id)
                .id(target.id)
        }
        .overlay(alignment: .top) {
            if deepLinkRouter.isResolving {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(Theme.brand)
                        .scaleEffect(0.8)

                    Text("Открываем ссылку…")
                        .font(.app(12, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Capsule().fill(Theme.surfaceRaised))
                .overlay(Capsule().stroke(Theme.strokeStrong, lineWidth: 1))
                .padding(.top, 8)
                .allowsHitTesting(false)
            }
        }
        .alert(
            "Не удалось открыть ссылку",
            isPresented: Binding(
                get: { deepLinkRouter.errorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        deepLinkRouter.errorMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deepLinkRouter.errorMessage ?? "")
        }
        .task {
            await account.restoreSession()
        }
        .onChange(of: account.profile?.id) { _, profileID in
            guard profileID != nil else { return }
            Task {
                await account.synchronizeLibrary(with: library)
            }
        }
    }
}
