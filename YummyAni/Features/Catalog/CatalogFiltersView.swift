import Foundation
import SwiftUI

struct CatalogFiltersView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CatalogFilters

    let genreCatalog: GenreCatalog?
    let onApply: (CatalogFilters) -> Void

    init(
        filters: CatalogFilters,
        genreCatalog: GenreCatalog?,
        onApply: @escaping (CatalogFilters) -> Void
    ) {
        _draft = State(initialValue: filters)
        self.genreCatalog = genreCatalog
        self.onApply = onApply
    }

    private var years: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((1990...current).reversed())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    genresSection
                    typesSection
                    statusSection
                    yearsSection
                    sortSection
                }
                .padding(Theme.contentPadding)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("ФИЛЬТРЫ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
        }
    }

    private var genresSection: some View {
        section(title: "Жанры") {
            if let genreCatalog, !genreCatalog.genres.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(genreCatalog.genres) { genre in
                        FilterChip(
                            title: genre.title,
                            isSelected: draft.genres.contains(genre.href)
                        ) {
                            toggleGenre(genre.href)
                        }
                    }
                }
            } else {
                Text("Жанры загружаются…")
                    .font(.app(12, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var typesSection: some View {
        section(title: "Тип") {
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(CatalogType.allCases) { type in
                    FilterChip(title: type.title, isSelected: draft.types.contains(type)) {
                        if draft.types.contains(type) {
                            draft.types.remove(type)
                        } else {
                            draft.types.insert(type)
                        }
                    }
                }
            }
        }
    }

    private var statusSection: some View {
        section(title: "Статус") {
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(CatalogStatus.allCases) { status in
                    FilterChip(
                        title: status.title,
                        isSelected: draft.status == status
                    ) {
                        draft.status = draft.status == status ? nil : status
                    }
                }
            }
        }
    }

    private var yearsSection: some View {
        section(title: "Годы выхода") {
            HStack(spacing: 10) {
                yearMenu(
                    title: "От",
                    year: draft.fromYear
                ) { year in
                    draft.fromYear = year
                    if let year, let to = draft.toYear, to < year {
                        draft.toYear = year
                    }
                }

                yearMenu(
                    title: "До",
                    year: draft.toYear
                ) { year in
                    draft.toYear = year
                    if let year, let from = draft.fromYear, from > year {
                        draft.fromYear = year
                    }
                }
            }
        }
    }

    private var sortSection: some View {
        section(title: "Сортировка") {
            Menu {
                ForEach(AnimeSort.allCases) { sort in
                    Button {
                        draft.sort = sort
                    } label: {
                        if draft.sort == sort {
                            Label(sort.title, systemImage: "checkmark")
                        } else {
                            Text(sort.title)
                        }
                    }
                }
            } label: {
                HStack {
                    Text(draft.sort.title)
                        .font(.app(12, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Theme.surfaceRaised)
                )
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            Button {
                draft = CatalogFilters()
            } label: {
                Text("СБРОСИТЬ")
                    .font(.app(10, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.surface)
                    )
            }
            .buttonStyle(.plain)

            Button {
                onApply(draft)
                dismiss()
            } label: {
                Text("ПРИМЕНИТЬ")
                    .font(.app(12, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.accentGradient)
                    )
                    .accentGlow(radius: 14, intensity: 0.3)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.contentPadding)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            Theme.backgroundElevated
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.stroke)
                        .frame(height: 1)
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(Theme.brand)
                    .frame(width: 3, height: 16)
                Text(title.uppercased())
                    .font(.app(12, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
            }

            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }

    private func yearMenu(title: String, year: Int?, onSelect: @escaping (Int?) -> Void) -> some View {
        Menu {
            Button("Любой") { onSelect(nil) }
            ForEach(years, id: \.self) { value in
                Button(String(value)) { onSelect(value) }
            }
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased())
                        .font(.app(8, weight: .bold))
                        .tracking(0.4)
                        .foregroundStyle(Theme.textTertiary)
                    Text(year.map { String($0) } ?? "Любой")
                        .font(.app(12, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Theme.surfaceRaised)
            )
        }
        .frame(maxWidth: .infinity)
    }

    private func toggleGenre(_ value: String) {
        if draft.genres.contains(value) {
            draft.genres.remove(value)
        } else {
            draft.genres.insert(value)
        }
    }
}
