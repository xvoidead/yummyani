import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var library: LibraryStore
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
        .task {
            await account.restoreSession()
        }
        .onChange(of: account.profile?.id) { _, profileID in
            guard profileID != nil else { return }
            Task {
                await account.synchronizeFavorites(with: library)
            }
        }
    }
}
