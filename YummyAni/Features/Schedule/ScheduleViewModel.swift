import Foundation
import Combine

@MainActor
final class ScheduleViewModel: ObservableObject {
    @Published private(set) var schedule: [ScheduleItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published var selectedDate = Calendar.current.startOfDay(for: Date())

    private let api = APIClient.shared
    private var didLoad = false
    private let calendar = Calendar.current

    var dates: [Date] {
        let today = calendar.startOfDay(for: Date())
        return (0..<14).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today)
        }
    }

    var itemsForSelectedDate: [ScheduleItem] {
        schedule
            .filter { item in
                guard let date = item.nextEpisodeDate else { return false }
                return calendar.isDate(date, inSameDayAs: selectedDate)
            }
            .sorted { lhs, rhs in
                let left = lhs.nextEpisodeDate ?? .distantFuture
                let right = rhs.nextEpisodeDate ?? .distantFuture
                if left == right {
                    return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                }
                return left < right
            }
    }

    var selectedDayTitle: String {
        Formatters.relativeDayTitle(for: selectedDate)
    }

    func count(for date: Date) -> Int {
        schedule.filter { item in
            guard let itemDate = item.nextEpisodeDate else { return false }
            return calendar.isDate(itemDate, inSameDayAs: date)
        }.count
    }

    func loadIfNeeded() async {
        guard !didLoad else { return }
        didLoad = true
        await load()
    }

    func refresh() async {
        await load()
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let loaded = try await api.schedule()
            schedule = loaded
            selectDefaultDateIfNeeded()
        } catch is CancellationError {
            // Отмена — не ошибка.
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }

    private func selectDefaultDateIfNeeded() {
        let today = calendar.startOfDay(for: Date())
        if count(for: today) > 0 {
            selectedDate = today
            return
        }
        if let nextDate = dates.first(where: { count(for: $0) > 0 }) {
            selectedDate = nextDate
        }
    }
}
