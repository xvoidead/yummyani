import SwiftUI

/// Р”РІСѓС…СѓСЂРѕРІРЅРµРІС‹Р№ РІС‹Р±РѕСЂ РѕР·РІСѓС‡РєРё Рё РїР»РµРµСЂР° РІ СЃС‚РёР»Рµ Apple TV+.
/// РЎРЅР°С‡Р°Р»Р° РІС‹Р±РёСЂР°РµС‚СЃСЏ СЃС‚СѓРґРёСЏ/РѕР·РІСѓС‡РєР° Р±РµР· РґСѓР±Р»РёРєР°С‚РѕРІ, Р·Р°С‚РµРј (РµСЃР»Рё РґРѕСЃС‚СѓРїРЅРѕ
/// РЅРµСЃРєРѕР»СЊРєРѕ РёСЃС‚РѕС‡РЅРёРєРѕРІ) вЂ” РєРѕРЅРєСЂРµС‚РЅС‹Р№ РїР»РµРµСЂ.
struct DubbingAndPlayerPicker: View {
    @EnvironmentObject private var library: LibraryStore

    let groups: [VideoGroup]
    let selectedGroup: VideoGroup?
    var currentEpisodeNumber: Int? = nil
    var horizontalPadding: CGFloat = Theme.contentPadding
    let onSelectGroup: (VideoGroup) -> Void

    @State private var showAllDubbings = false

    private var dubbings: [DubbingOption] {
        VideoGrouping.dubbings(from: groups)
    }

    private var selectedDubbing: DubbingOption? {
        guard let selectedGroup else { return dubbings.first }
        return dubbings.first(where: { $0.id == selectedGroup.cleanDubbing.lowercased() })
            ?? dubbings.first
    }

    private var availablePlayers: [VideoGroup] {
        selectedDubbing?.groups ?? []
    }

    var body: some View {
        let options = dubbings
        if !options.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if options.count > 1 {
                    dubbingRow(options: options)
                }

                if availablePlayers.count > 1 {
                    playerRow(players: availablePlayers)
                } else if options.count == 1, let single = availablePlayers.first {
                    singleInfoRow(group: single)
                }
            }
            .sheet(isPresented: $showAllDubbings) {
                DubbingPickerSheet(
                    dubbings: options,
                    selectedDubbingID: selectedDubbing?.id,
                    currentEpisodeNumber: currentEpisodeNumber,
                    preferredPlayer: selectedGroup?.cleanPlayer
                ) { group in
                    onSelectGroup(group)
                    library.rememberSelectedGroup(group)
                    showAllDubbings = false
                }
            }
        }
    }

    private func dubbingRow(options: [DubbingOption]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if options.count > 2 {
                        allDubbingsButton(count: options.count)
                    }

                    ForEach(options) { option in
                        dubbingChip(option: option)
                            .id(option.id)
                    }
                }
                .padding(.horizontal, horizontalPadding)
            }
            .onChange(of: selectedDubbing?.id) { _, newID in
                guard let newID else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(newID, anchor: .center)
                }
            }
        }
    }

    private func allDubbingsButton(count: Int) -> some View {
        Button {
            showAllDubbings = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.brand)
                Text("Р’СЃРµ (\(count))")
                    .font(.app(12.5, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("РћС‚РєСЂС‹С‚СЊ СЃРїРёСЃРѕРє РІСЃРµС… РѕР·РІСѓС‡РµРє")
    }

    private func dubbingChip(option: DubbingOption) -> some View {
        let isSelected = selectedDubbing?.id == option.id
        let isPinned = library.isPinnedDubbing(option.displayName)
        return Button {
            selectDubbing(option)
        } label: {
            dubbingChipLabel(option: option, isSelected: isSelected, isPinned: isPinned)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                library.togglePinnedDubbing(option.displayName)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Label(
                    isPinned ? "РЈР±СЂР°С‚СЊ РѕР·РІСѓС‡РєСѓ РїРѕ СѓРјРѕР»С‡Р°РЅРёСЋ" : "РЎРґРµР»Р°С‚СЊ РѕР·РІСѓС‡РєРѕР№ РїРѕ СѓРјРѕР»С‡Р°РЅРёСЋ",
                    systemImage: isPinned ? "star.slash" : "star.fill"
                )
            }
        }
    }

    private func dubbingChipLabel(option: DubbingOption, isSelected: Bool, isPinned: Bool) -> some View {
        HStack(spacing: 6) {
            if isPinned {
                Image(systemName: "star.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isSelected ? Color.white : Theme.gold)
            }

            Text(option.displayName)
                .font(.app(13, weight: isSelected ? .bold : .semibold))
                .foregroundStyle(isSelected ? Color.white : Theme.textPrimary)
                .lineLimit(1)

            Text("\(option.maxEpisodeCount)")
                .font(.app(10.5, weight: .bold))
                .foregroundStyle(isSelected ? Color.white.opacity(0.88) : Theme.textTertiary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.white.opacity(0.20) : Color.white.opacity(0.08))
                )
        }
        .padding(.horizontal, 13)
        .frame(height: 38)
        .background(
            Capsule()
                .fill(isSelected ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Material.ultraThinMaterial))
        )
        .overlay(
            Capsule()
                .stroke(
                    isSelected ? Color.white.opacity(0.28) : (isPinned ? Theme.gold.opacity(0.55) : Color.white.opacity(0.10)),
                    lineWidth: 1
                )
        )
    }

    private func playerRow(players: [VideoGroup]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "play.tv")
                        .font(.system(size: 11, weight: .semibold))
                    Text("РџР»РµРµСЂ")
                        .font(.app(11.5, weight: .semibold))
                }
                .foregroundStyle(Theme.textTertiary)
                .padding(.trailing, 2)

                ForEach(players) { group in
                    let isSelected = selectedGroup?.id == group.id
                    Button {
                        onSelectGroup(group)
                        library.rememberSelectedGroup(group)
                    } label: {
                        HStack(spacing: 5) {
                            Text(group.cleanPlayer)
                                .font(.app(12, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? Theme.brand : Theme.textSecondary)
                                .lineLimit(1)

                            if group.episodeCount != selectedDubbing?.maxEpisodeCount {
                                Text("В· \(group.episodeCount)")
                                    .font(.app(10.5, weight: .semibold))
                                    .foregroundStyle(isSelected ? Theme.brand.opacity(0.85) : Theme.textTertiary)
                            }
                        }
                        .padding(.horizontal, 11)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isSelected ? Theme.brand.opacity(0.16) : Color.white.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(
                                    isSelected ? Theme.brand.opacity(0.65) : Color.white.opacity(0.08),
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, horizontalPadding)
        }
    }

    private func singleInfoRow(group: VideoGroup) -> some View {
        HStack(spacing: 8) {
            Label(group.cleanDubbing, systemImage: "waveform")
                .font(.app(12, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            Text("В·")
                .foregroundStyle(Theme.textTertiary)

            Text(group.cleanPlayer)
                .font(.app(12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.horizontal, horizontalPadding)
    }

    private func selectDubbing(_ option: DubbingOption) {
        guard let target = VideoGrouping.preferredGroup(
            in: option,
            matchingEpisode: currentEpisodeNumber,
            preferredPlayer: selectedGroup?.cleanPlayer
        ) else {
            return
        }
        library.rememberSelectedGroup(target)
        onSelectGroup(target)
    }
}

/// РџРѕР»РЅРѕС†РµРЅРЅС‹Р№ Р»РёСЃС‚ РїРѕРёСЃРєР° Рё РІС‹Р±РѕСЂР° РѕР·РІСѓС‡РєРё, РµСЃР»Рё РґРѕСЃС‚СѓРїРЅРѕ РјРЅРѕРіРѕ СЃС‚СѓРґРёР№.
private struct DubbingPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore

    let dubbings: [DubbingOption]
    let selectedDubbingID: String?
    let currentEpisodeNumber: Int?
    let preferredPlayer: String?
    let onSelect: (VideoGroup) -> Void

    @State private var searchText = ""

    private var filtered: [DubbingOption] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return dubbings }
        return dubbings.filter { option in
            option.displayName.localizedCaseInsensitiveContains(query) ||
            option.playerNames.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { option in
                    row(for: option)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .searchable(text: $searchText, prompt: "РџРѕРёСЃРє РѕР·РІСѓС‡РєРё РёР»Рё РїР»РµРµСЂР°")
            .navigationTitle("Р’С‹Р±РѕСЂ РѕР·РІСѓС‡РєРё")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Р—Р°РєСЂС‹С‚СЊ") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func row(for option: DubbingOption) -> some View {
        let isSelected = option.id == selectedDubbingID
        let isPinned = library.isPinnedDubbing(option.displayName)
        return HStack(spacing: 12) {
            Button {
                select(option)
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        titleLine(for: option, isSelected: isSelected)
                        metaLine(for: option)
                    }

                    Spacer(minLength: 8)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            pinButton(for: option, isPinned: isPinned)
        }
        .listRowBackground(
            isSelected
                ? Theme.brand.opacity(0.12)
                : Theme.surface.opacity(0.7)
        )
    }

    private func select(_ option: DubbingOption) {
        guard let target = VideoGrouping.preferredGroup(
            in: option,
            matchingEpisode: currentEpisodeNumber,
            preferredPlayer: preferredPlayer
        ) else { return }
        onSelect(target)
    }

    private func titleLine(for option: DubbingOption, isSelected: Bool) -> some View {
        HStack(spacing: 6) {
            Text(option.displayName)
                .font(.app(15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.brand)
            }
        }
    }

    private func metaLine(for option: DubbingOption) -> some View {
        HStack(spacing: 6) {
            Text(episodeCountText(for: option))
                .font(.app(12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)

            Text("В·")
                .foregroundStyle(Theme.textTertiary)

            Text(option.playerNames.joined(separator: " / "))
                .font(.app(12, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }
    }

    private func episodeCountText(for option: DubbingOption) -> String {
        let count = option.maxEpisodeCount
        let word = Formatters.plural(count, one: "СЃРµСЂРёСЏ", few: "СЃРµСЂРёРё", many: "СЃРµСЂРёР№")
        return "\(count) \(word)"
    }

    private func pinButton(for option: DubbingOption, isPinned: Bool) -> some View {
        Button {
            library.togglePinnedDubbing(option.displayName)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            Image(systemName: isPinned ? "star.fill" : "star")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isPinned ? Theme.gold : Theme.textTertiary)
                .frame(width: 34, height: 34)
                .background(
                    Circle()
                        .fill(isPinned ? Theme.gold.opacity(0.14) : Color.white.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPinned ? "РЈР±СЂР°С‚СЊ РёР· РѕР·РІСѓС‡РµРє РїРѕ СѓРјРѕР»С‡Р°РЅРёСЋ" : "РЎРґРµР»Р°С‚СЊ РѕР·РІСѓС‡РєРѕР№ РїРѕ СѓРјРѕР»С‡Р°РЅРёСЋ")
    }
}
