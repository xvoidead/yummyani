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
                VStack(spacing: 16) {
                    genresSection
                    typesSection
                    statusSection
                    yearsSection
                    sortSection
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Фильтры")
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
                FlowLayout(spacing: 8, lineSpacing: 8) {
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
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var typesSection: some View {
        section(title: "Тип") {
            FlowLayout(spacing: 8, lineSpacing: 8) {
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
            FlowLayout(spacing: 8, lineSpacing: 8) {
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
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.surfaceRaised)
                )
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button {
                draft = CatalogFilters()
            } label: {
                Text("Сбросить")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Theme.surface)
                    )
            }
            .buttonStyle(.plain)

            Button {
                onApply(draft)
                dismiss()
            } label: {
                Text("Применить")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Theme.accentGradient)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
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
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 16)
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
                    Text(title)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                    Text(year.map { String($0) } ?? "Любой")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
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
