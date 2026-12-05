import Foundation
import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject private var navigation: AppNavigation
    @StateObject private var viewModel = ScheduleViewModel()

    var body: some View {
        NavigationStack(path: $navigation.schedulePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    dateStrip
                    content
                }
                .padding(.top, 8)
                .padding(.bottom, Theme.tabBarClearance)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Расписание")
            .navigationBarTitleDisplayMode(.large)
            .toolbar(.hidden, for: .tabBar)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .anime(let anime):
                    AnimeDetailView(anime: anime)
                case .animeID(let id, let title):
                    AnimeDetailLoaderView(animeID: id, title: title)
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
            .task {
                await viewModel.loadIfNeeded()
            }
        }
    }

    private var dateStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.dates, id: \.self) { date in
                    dateChip(date)
                }
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    private func dateChip(_ date: Date) -> some View {
        let isSelected = Calendar.current.isDate(date, inSameDayAs: viewModel.selectedDate)
        let count = viewModel.count(for: date)

        return Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                viewModel.selectedDate = Calendar.current.startOfDay(for: date)
            }
        } label: {
            VStack(spacing: 3) {
                Text(Formatters.shortWeekday(date).uppercased())
                    .font(.app(9.5, weight: .bold))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Theme.textTertiary)

                Text(Formatters.dayNumber(date))
                    .font(.app(20, weight: .bold))
                    .foregroundStyle(isSelected ? Color.white : Theme.textPrimary)

                HStack(spacing: 3) {
                    if count > 0 {
                        Circle()
                            .fill(isSelected ? Color.white : Theme.gold)
                            .frame(width: 4, height: 4)
                    }
                    Text(Formatters.monthShort(date))
                        .font(.app(9.5, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Theme.textTertiary)
                }
            }
            .frame(width: 56, height: 76)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        isSelected
                            ? Theme.accentGradient
                            : LinearGradient(colors: [Theme.surface, Theme.surface], startPoint: .top, endPoint: .bottom)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Color.white.opacity(0.22) : Theme.stroke, lineWidth: 1)
            )
            .shadow(color: isSelected ? Theme.brand.opacity(0.32) : Color.clear, radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Formatters.weekday(date)), \(Formatters.dayMonth(date))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.schedule.isEmpty {
            scheduleSkeleton
        } else if let message = viewModel.errorMessage, viewModel.schedule.isEmpty {
            ErrorStateView(message: message) {
                Task { await viewModel.refresh() }
            }
            .padding(.top, 24)
        } else {
            HStack(alignment: .center, spacing: 8) {
                Text(viewModel.selectedDayTitle)
                    .font(.app(18, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

                let count = viewModel.itemsForSelectedDate.count
                if count > 0 {
                    Text(Formatters.episodes(count))
                        .font(.app(11, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.brand.opacity(0.14)))
                }

                Spacer()
            }
            .padding(.horizontal, Theme.contentPadding)

            let items = viewModel.itemsForSelectedDate
            if items.isEmpty {
                EmptyStateView(
                    icon: "calendar",
                    title: "Здесь пока пусто",
                    message: "На этот день серии не запланированы. Выберите другую дату или обновите расписание."
                )
                .padding(.top, 10)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(items) { item in
                        NavigationLink(value: AppRoute.animeID(id: item.animeID, title: item.title)) {
                            ScheduleRow(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }
        }
    }

    private var scheduleSkeleton: some View {
        VStack(spacing: 10) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 60, height: 86)

                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(height: 14)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 120, height: 11)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 190, height: 10)
                    }

                    Spacer()
                }
                .padding(10)
                .surfaceCard()
            }
        }
        .padding(.horizontal, Theme.contentPadding)
        .padding(.top, 4)
    }
}

private struct ScheduleRow: View {
    let item: ScheduleItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RemoteImage(url: item.poster?.thumbnailURL)
                .frame(width: 62, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.app(14, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if let episode = item.upcomingEpisodeText {
                    Text(episode)
                        .font(.app(11.5, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                }

                if let description = item.description?.cleanedHTML.nilIfEmpty {
                    Text(description)
                        .font(.app(11.5, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 6) {
                if let time = item.airTimeText {
                    Text(time)
                        .font(.app(12, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.surfaceRaised))
                        .overlay(Capsule().stroke(Theme.stroke, lineWidth: 1))
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 2)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 14)
    }
}
