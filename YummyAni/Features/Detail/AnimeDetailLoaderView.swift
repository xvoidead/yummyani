import Foundation
import SwiftUI

struct AnimeDetailLoaderView: View {
    let animeID: Int
    let title: String

    @StateObject private var viewModel = AnimeDetailLoaderViewModel()

    var body: some View {
        Group {
            if let anime = viewModel.anime {
                AnimeDetailView(anime: anime)
            } else if let message = viewModel.errorMessage {
                ErrorStateView(message: message) {
                    Task { await viewModel.load(animeID: animeID) }
                }
                .frame(maxHeight: .infinity)
            } else {
                loadingView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle(viewModel.anime == nil ? title : "")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadIfNeeded(animeID: animeID)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(Theme.accent)
                .scaleEffect(1.15)

            Text("ЗАГРУЖАЕМ АНИМЕ…")
                .font(.app(10, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
