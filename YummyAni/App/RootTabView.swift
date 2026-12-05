import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var deepLinkRouter: DeepLinkRouter
    @State private var selectedTab = 0
    @State private var showAccount = false

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(
                onAccountTap: { showAccount = true },
                onSearchTap: { selectedTab = 1 }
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
                    Label("Моё", systemImage: "heart.fill")
                }
                .tag(3)
        }
        .sheet(isPresented: $showAccount) {
            AccountSheet()
        }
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

                    Text("ОТКРЫВАЕМ ССЫЛКУ…")
                        .font(.app(9, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(
                    Capsule()
                        .fill(Theme.surfaceRaised)
                )
                .overlay(
                    Capsule()
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .padding(.top, 6)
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
