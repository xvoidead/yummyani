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
            .navigationTitle("Расписание")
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
            .padding(.horizontal, 20)
        }
    }

    private func dateChip(_ date: Date) -> some View {
        let isSelected = Calendar.current.isDate(date, inSameDayAs: viewModel.selectedDate)
        let count = viewModel.count(for: date)

        return Button {
            viewModel.selectedDate = Calendar.current.startOfDay(for: date)
        } label: {
            VStack(spacing: 4) {
                Text(Formatters.shortWeekday(date))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isSelected ? Theme.background.opacity(0.7) : Theme.textTertiary)

                Text(Formatters.dayNumber(date))
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(isSelected ? Theme.background : Theme.textPrimary)

                HStack(spacing: 3) {
                    if count > 0 {
                        Circle()
                            .fill(isSelected ? Theme.background.opacity(0.65) : Theme.accent)
                            .frame(width: 4, height: 4)
                    }
                    Text(Formatters.monthShort(date))
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(isSelected ? Theme.background.opacity(0.7) : Theme.textTertiary)
                }
            }
            .frame(width: 54, height: 72)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(isSelected ? Theme.accent : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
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
            HStack(alignment: .firstTextBaseline) {
                Text(viewModel.selectedDayTitle)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)

                let count = viewModel.itemsForSelectedDate.count
                if count > 0 {
                    Text("\(count) \(Formatters.plural(count, one: "серия", few: "серии", many: "серий"))")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }

                Spacer()
            }
            .padding(.horizontal, 20)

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
                        NavigationLink {
                            AnimeDetailLoaderView(animeID: item.animeID, title: item.title)
                        } label: {
                            ScheduleRow(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private var scheduleSkeleton: some View {
        VStack(spacing: 10) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 58, height: 82)

                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(height: 13)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 120, height: 10)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.surface)
                            .frame(width: 190, height: 9)
                    }

                    Spacer()
                }
                .padding(10)
                .surfaceCard(cornerRadius: 16)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }
}

private struct ScheduleRow: View {
    let item: ScheduleItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RemoteImage(url: item.poster?.thumbnailURL)
                .frame(width: 58, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 5) {
                Text(item.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if let episode = item.upcomingEpisodeText {
                    Text(episode)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }

                if let description = item.description?.cleanedHTML.nilIfEmpty {
                    Text(description)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 4) {
                if let time = item.airTimeText {
                    Text(time)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Theme.surfaceRaised)
                        )
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 4)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 16)
    }
}
