import Foundation

enum Formatters {
    static let ruLocale = Locale(identifier: "ru_RU")

    static func rating(_ value: Double?) -> String? {
        guard let value, value > 0 else { return nil }
        let text = String(format: "%.2f", value)
        return text.replacingOccurrences(of: ".", with: ",")
    }

    static func decimal(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }

    static func views(_ value: Int?) -> String? {
        guard let value, value > 0 else { return nil }
        if value >= 1_000_000 {
            return "\(decimal(Double(value) / 1_000_000)) млн"
        }
        if value >= 1_000 {
            return "\(Int((Double(value) / 1_000).rounded())) тыс."
        }
        return String(value)
    }

    static func duration(_ seconds: Int?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        let minutes = max(1, Int((Double(seconds) / 60).rounded()))
        return "\(minutes) мин"
    }

    /// Время просмотра в формате 12:34 или 1:02:34.
    static func playbackTime(_ seconds: Int?) -> String? {
        guard let seconds, seconds >= 0 else { return nil }
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainder = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainder)
        }
        return String(format: "%d:%02d", minutes, remainder)
    }

    static func fullDate(_ date: Date) -> String {
        fullDateFormatter.string(from: date)
    }

    static func episodes(_ count: Int) -> String {
        "\(count) \(plural(count, one: "серия", few: "серии", many: "серий"))"
    }

    static func episodeLabel(_ number: Int) -> String {
        "\(number) \(plural(number, one: "серия", few: "серии", many: "серий"))"
    }

    static func plural(_ count: Int, one: String, few: String, many: String) -> String {
        let mod10 = count % 10
        let mod100 = count % 100
        if mod10 == 1 && mod100 != 11 { return one }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return few }
        return many
    }

    static func dayMonth(_ date: Date) -> String {
        dayMonthFormatter.string(from: date)
    }

    static func weekday(_ date: Date) -> String {
        let value = weekdayFormatter.string(from: date)
        return value.prefix(1).uppercased() + value.dropFirst()
    }

    static func shortWeekday(_ date: Date) -> String {
        let value = shortWeekdayFormatter.string(from: date)
        return value.prefix(1).uppercased() + value.dropFirst()
    }

    static func dayNumber(_ date: Date) -> String {
        dayNumberFormatter.string(from: date)
    }

    static func monthShort(_ date: Date) -> String {
        monthShortFormatter.string(from: date)
    }

    static func time(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    static func monthYear(_ unixTimestamp: Int) -> String? {
        guard unixTimestamp > 0 else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(unixTimestamp))
        return monthYearFormatter.string(from: date)
    }

    static func relativeDayTitle(for date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Сегодня" }
        if calendar.isDateInTomorrow(date) { return "Завтра" }
        if let afterTomorrow = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: Date())),
           calendar.isDate(date, inSameDayAs: afterTomorrow) {
            return "Послезавтра"
        }
        return "\(weekday(date)), \(dayMonth(date))"
    }

    static func groupedNumber(_ value: Int) -> String {
        numberFormatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    private static let dayMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.setLocalizedDateFormatFromTemplate("d MMMM")
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let fullDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "d MMMM yyyy"
        return formatter
    }()

    private static let shortWeekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "EE"
        return formatter
    }()

    private static let dayNumberFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "d"
        return formatter
    }()

    private static let monthShortFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "LLL"
        return formatter
    }()

    private static let monthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.dateFormat = "LLLL yyyy"
        return formatter
    }()

    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = ruLocale
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()
}
