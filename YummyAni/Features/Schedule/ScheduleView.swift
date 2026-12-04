import Foundation
import SwiftUI

struct ScheduleView: View {
    @StateObject private var viewModel = ScheduleViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    dateStrip

                    content
                }
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("РАСПИСАНИЕ")
            .navigationBarTitleDisplayMode(.inline)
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
            HStack(spacing: 6) {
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
            viewModel.selectedDate = Calendar.current.startOfDay(for: date)
        } label: {
            VStack(spacing: 2) {
                Text(Formatters.shortWeekday(date).uppercased())
                    .font(.app(8, weight: .bold))
                    .tracking(0.4)
                    .foregroundStyle(isSelected ? Color.white.opacity(0.78) : Theme.textTertiary)

                Text(Formatters.dayNumber(date))
                    .font(.app(20, weight: .bold))
                    .foregroundStyle(isSelected ? Color.white : Theme.textPrimary)

                HStack(spacing: 2) {
                    if count > 0 {
                        Circle()
                            .fill(isSelected ? Color.white.opacity(0.7) : Theme.gold)
                            .frame(width: 3, height: 3)
                    }
                    Text(Formatters.monthShort(date).uppercased())
                        .font(.app(8, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.7) : Theme.textTertiary)
                }
            }
            .frame(width: 52, height: 66)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isSelected ? Theme.brand : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(isSelected ? Color.clear : Theme.stroke, lineWidth: 1)
            )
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
                Rectangle()
                    .fill(Theme.brand)
                    .frame(width: 3, height: 18)

                Text(viewModel.selectedDayTitle.uppercased())
                    .font(.app(13, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.textPrimary)

                let count = viewModel.itemsForSelectedDate.count
                if count > 0 {
                    Text("\(count) \(Formatters.plural(count, one: "серия", few: "серии", many: "серий"))")
                        .font(.app(10, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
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
                LazyVStack(spacing: 8) {
                    ForEach(items) { item in
                        NavigationLink {
                            AnimeDetailLoaderView(animeID: item.animeID, title: item.title)
                        } label: {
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
        VStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 56, height: 80)

                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Theme.surface)
                            .frame(height: 13)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 120, height: 10)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 190, height: 9)
                    }

                    Spacer()
                }
                .padding(9)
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
        HStack(alignment: .top, spacing: 10) {
            RemoteImage(url: item.poster?.thumbnailURL)
                .frame(width: 56, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title.uppercased())
                    .font(.app(11, weight: .bold))
                    .tracking(0.2)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if let episode = item.upcomingEpisodeText {
                    Text(episode.uppercased())
                        .font(.app(9, weight: .bold))
                        .tracking(0.3)
                        .foregroundStyle(Theme.brand)
                }

                if let description = item.description?.cleanedHTML.nilIfEmpty {
                    Text(description)
                        .font(.app(10, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 4) {
                if let time = item.airTimeText {
                    Text(time)
                        .font(.app(11, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Theme.surfaceRaised)
                        )
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 4)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }
}
