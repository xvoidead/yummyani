import SwiftUI

/// Полноэкранная карточка, открытая по внешней ссылке. Закрывается крестиком,
/// потому что у неё нет родительского NavigationStack с кнопкой «назад».
struct DeepLinkAnimeView: View {
    @Environment(\.dismiss) private var dismiss

    let animeID: Int

    var body: some View {
        NavigationStack {
            AnimeDetailLoaderView(animeID: animeID, title: "Аниме")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 32, height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(Color.black.opacity(0.55))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Закрыть")
                    }
                }
                .navigationBarBackButtonHidden(true)
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .anime(let anime):
                        AnimeDetailView(anime: anime)
                    case .animeID(let id, let title):
                        AnimeDetailLoaderView(animeID: id, title: title)
                    }
                }
        }
        .preferredColorScheme(.dark)
    }
}
