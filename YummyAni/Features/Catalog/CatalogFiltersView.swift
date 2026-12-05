import Foundation
import SwiftUI

private enum GenreSelectionMode: String, CaseIterable, Identifiable {
    case include
    case exclude

    var id: String { rawValue }

    var title: String {
        switch self {
        case .include: return "Включить"
        case .exclude: return "Исключить"
        }
    }
}

struct CatalogFiltersView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CatalogFilters
    @State private var genreMode: GenreSelectionMode = .include
    @State private var genreSearch = ""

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
        return Array((1980...current).reversed())
    }

    private var episodeMenuValues: [Int] {
        [1, 6, 12, 13, 24, 26, 36, 50, 100, 200]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    presetsSection
                    genresSection
                    typesSection
                    statusSection
                    seasonAndYearsSection
                    episodesSection
                    ratingAndAgeSection
                    personalFilterSection
                    sortSection
                }
                .padding(Theme.contentPadding)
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

    // MARK: - Presets

    private var presetsSection: some View {
        section(title: "Быстрые подборки") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CatalogPreset.allCases) { preset in
                        FilterChip(
                            title: preset.title,
                            icon: preset.icon,
                            isSelected: draft.matches(preset)
                        ) {
                            if draft.matches(preset) {
                                draft = CatalogFilters()
                            } else {
                                draft = preset.makeFilters()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Genres (Grouped + Include/Exclude)

    private var genresSection: some View {
        section(title: "Жанры") {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Режим жанров", selection: $genreMode) {
                    ForEach(GenreSelectionMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                    TextField("Найти жанр…", text: $genreSearch)
                        .font(.app(13, weight: .regular))
                        .foregroundStyle(Theme.textPrimary)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !genreSearch.isEmpty {
                        Button {
                            genreSearch = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.surfaceRaised))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Theme.stroke, lineWidth: 1))

                if let genreCatalog, !genreCatalog.genres.isEmpty {
                    let query = genreSearch.trimmed.lowercased()
                    let groups = genreCatalog.groups.sorted(by: { $0.id < $1.id })

                    if !groups.isEmpty && query.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(groups) { group in
                                let groupGenres = genreCatalog.genres.filter { $0.groupID == group.id }
                                if !groupGenres.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(group.title)
                                            .font(.app(11.5, weight: .bold))
                                            .foregroundStyle(Theme.textSecondary)

                                        genreFlow(groupGenres)
                                    }
                                }
                            }

                            let ungrouped = genreCatalog.genres.filter { genre in
                                !groups.contains(where: { $0.id == genre.groupID })
                            }
                            if !ungrouped.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Другое")
                                        .font(.app(11.5, weight: .bold))
                                        .foregroundStyle(Theme.textSecondary)

                                    genreFlow(ungrouped)
                                }
                            }
                        }
                    } else {
                        let matching = query.isEmpty
                            ? genreCatalog.genres
                            : genreCatalog.genres.filter { $0.title.lowercased().contains(query) }

                        if matching.isEmpty {
                            Text("Жанр не найден")
                                .font(.app(12, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        } else {
                            genreFlow(matching)
                        }
                    }
                } else {
                    Text("Жанры загружаются…")
                        .font(.app(12, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
    }

    private func genreFlow(_ genres: [GenreFilter]) -> some View {
        FlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(genres) { genre in
                let isIncluded = draft.genres.contains(genre.href)
                let isExcluded = draft.excludeGenres.contains(genre.href)
                let label = isExcluded ? "− \(genre.title)" : genre.title
                let tone: Color = isExcluded ? Theme.danger : Theme.brand

                FilterChip(
                    title: label,
                    isSelected: isIncluded || isExcluded,
                    tone: tone
                ) {
                    toggleGenre(genre.href)
                }
            }
        }
    }

    // MARK: - Type, Status, Season, Years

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

    private var seasonAndYearsSection: some View {
        section(title: "Сезон и годы выхода") {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(CatalogSeason.allCases) { season in
                        FilterChip(
                            title: season.title,
                            isSelected: draft.season == season
                        ) {
                            draft.season = draft.season == season ? nil : season
                        }
                    }
                }

                HStack(spacing: 10) {
                    yearMenu(title: "Год от", year: draft.fromYear) { year in
                        draft.fromYear = year
                        if let year, let to = draft.toYear, to < year {
                            draft.toYear = year
                        }
                    }

                    yearMenu(title: "Год до", year: draft.toYear) { year in
                        draft.toYear = year
                        if let year, let from = draft.fromYear, from > year {
                            draft.fromYear = year
                        }
                    }
                }
            }
        }
    }

    // MARK: - Episodes

    private var episodesSection: some View {
        section(title: "Количество серий") {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    episodePresetChip(title: "Любое", from: nil, to: nil)
                    episodePresetChip(title: "1 серия", from: 1, to: 1)
                    episodePresetChip(title: "До 12", from: 1, to: 12)
                    episodePresetChip(title: "13–24", from: 13, to: 24)
                    episodePresetChip(title: "25+", from: 25, to: nil)
                }

                HStack(spacing: 10) {
                    numberMenu(
                        title: "Серий от",
                        value: draft.epFrom,
                        options: episodeMenuValues
                    ) { val in
                        draft.epFrom = val
                        if let val, let to = draft.epTo, to < val {
                            draft.epTo = val
                        }
                    }

                    numberMenu(
                        title: "Серий до",
                        value: draft.epTo,
                        options: episodeMenuValues
                    ) { val in
                        draft.epTo = val
                        if let val, let from = draft.epFrom, from > val {
                            draft.epFrom = val
                        }
                    }
                }
            }
        }
    }

    private func episodePresetChip(title: String, from: Int?, to: Int?) -> some View {
        let isSelected = draft.epFrom == from && draft.epTo == to
        return FilterChip(title: title, isSelected: isSelected) {
            draft.epFrom = from
            draft.epTo = to
        }
    }

    // MARK: - Rating & Age

    private var ratingAndAgeSection: some View {
        section(title: "Рейтинг и возраст") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Минимальный рейтинг")
                    .font(.app(11.5, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)

                FlowLayout(spacing: 6, lineSpacing: 6) {
                    let ratings: [Double?] = [nil, 6.0, 7.0, 7.5, 8.0, 8.5, 9.0]
                    ForEach(ratings.indices, id: \.self) { index in
                        let value = ratings[index]
                        let label = value.map { "от \(Formatters.decimal($0))" } ?? "Любой"
                        FilterChip(
                            title: label,
                            isSelected: draft.minRating == value
                        ) {
                            draft.minRating = value
                        }
                    }
                }

                Text("Возрастной рейтинг")
                    .font(.app(11.5, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 2)

                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(CatalogAgeRating.allCases) { age in
                        FilterChip(
                            title: age.title,
                            isSelected: draft.minAge == age
                        ) {
                            draft.minAge = draft.minAge == age ? nil : age
                        }
                    }
                }
            }
        }
    }

    // MARK: - Personal filter

    private var personalFilterSection: some View {
        section(title: "Персонально") {
            Toggle(isOn: $draft.excludeUserLists) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Скрыть мои списки")
                        .font(.app(13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Исключить тайтлы из «Смотрю», «Просмотрено», «Брошено» и др.")
                        .font(.app(11, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .tint(Theme.brand)
        }
    }

    // MARK: - Sort

    private var sortSection: some View {
        section(title: "Сортировка") {
            VStack(spacing: 10) {
                Menu {
                    ForEach(AnimeSort.allCases) { sort in
                        Button {
                            draft.sort = sort
                            draft.sortForward = sort.isAscendingByDefault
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
                            .font(.app(13, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.surfaceRaised)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    )
                }

                if draft.sort != .random {
                    Picker("Направление", selection: $draft.sortForward) {
                        Text("По убыванию").tag(false)
                        Text("По возрастанию").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            }
        }
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                draft = CatalogFilters()
            } label: {
                Text("Сбросить")
                    .font(.app(13, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 18)
                    .frame(height: 46)
                    .background(Capsule().fill(Theme.surfaceRaised))
                    .overlay(Capsule().stroke(Theme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                onApply(draft)
                dismiss()
            } label: {
                Text(draft.activeCount > 0 ? "Показать · \(draft.activeCount)" : "Применить")
                    .font(.app(14, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Capsule().fill(Theme.accentGradient))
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
                        .frame(height: 0.5)
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - Helpers

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.app(14, weight: .bold))
                .foregroundStyle(Theme.textPrimary)

            content()
        }
        .padding(14)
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
            pickerLabel(title: title, value: year.map { String($0) } ?? "Любой")
        }
        .frame(maxWidth: .infinity)
    }

    private func numberMenu(title: String, value: Int?, options: [Int], onSelect: @escaping (Int?) -> Void) -> some View {
        Menu {
            Button("Любое") { onSelect(nil) }
            ForEach(options, id: \.self) { option in
                Button(String(option)) { onSelect(option) }
            }
        } label: {
            pickerLabel(title: title, value: value.map { String($0) } ?? "Любое")
        }
        .frame(maxWidth: .infinity)
    }

    private func pickerLabel(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.app(10, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                Text(value)
                    .font(.app(13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.surfaceRaised)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }

    private func toggleGenre(_ value: String) {
        switch genreMode {
        case .include:
            draft.excludeGenres.remove(value)
            if draft.genres.contains(value) {
                draft.genres.remove(value)
            } else {
                draft.genres.insert(value)
            }
        case .exclude:
            draft.genres.remove(value)
            if draft.excludeGenres.contains(value) {
                draft.excludeGenres.remove(value)
            } else {
                draft.excludeGenres.insert(value)
            }
        }
    }
}
