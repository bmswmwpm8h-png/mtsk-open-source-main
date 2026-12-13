//
//  ReadingStatsViewModel.swift
//  mtsk
//
//  阅读统计 PR2：从 ReadingStatsRepositoryProtocol 读出「阅读统计」页要的几块——
//  今日/本周时长、近 7 天柱状图、连续阅读天数、本周常读书籍排行。
//

import Foundation

@MainActor
final class ReadingStatsViewModel: ObservableObject {
    struct DayBar: Identifiable, Equatable {
        let id: String
        let date: Date
        let seconds: Int
        let isToday: Bool
    }

    struct BookRanking: Identifiable, Equatable {
        let bookID: String
        let mediaType: ReadingMediaType
        let title: String
        let seconds: Int
        var id: String { "\(bookID)#\(mediaType.rawValue)" }
    }

    @Published private(set) var isLoading = false
    @Published private(set) var todaySeconds = 0
    @Published private(set) var weekSeconds = 0
    @Published private(set) var streakDays = 0
    @Published private(set) var dailyBars: [DayBar] = []
    @Published private(set) var topBooks: [BookRanking] = []
    @Published var errorMessage: String?

    /// 连续天数往前看多久：够用又不会把整张表都扫一遍。
    private static let streakLookbackDays = 120
    private static let topBooksLimit = 5

    private let repository: any ReadingStatsRepositoryProtocol
    private let nowProvider: () -> Date
    private let calendar: Calendar

    init(
        repository: any ReadingStatsRepositoryProtocol,
        nowProvider: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.repository = repository
        self.nowProvider = nowProvider
        self.calendar = calendar
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        let now = nowProvider()
        let todayStart = calendar.startOfDay(for: now)
        let days: [Date] = (0..<7).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: todayStart)
        }
        let dayKeys = days.map { ReadingSessionTiming.dayKey(for: $0, calendar: calendar) }

        do {
            let totals = try await repository.fetchDailyTotals(dayKeys: dayKeys)
            let bars = zip(days, dayKeys).map { date, key in
                DayBar(id: key, date: date, seconds: totals[key] ?? 0, isToday: calendar.isDate(date, inSameDayAs: now))
            }
            dailyBars = bars
            todaySeconds = bars.last?.seconds ?? 0
            weekSeconds = bars.reduce(0) { $0 + $1.seconds }

            let bookTotals = try await repository.fetchBookTotals(dayKeys: dayKeys, limit: Self.topBooksLimit)
            topBooks = bookTotals.map { BookRanking(bookID: $0.bookID, mediaType: $0.mediaType, title: $0.bookTitle, seconds: $0.seconds) }

            guard let lookbackStart = calendar.date(byAdding: .day, value: -Self.streakLookbackDays, to: todayStart) else {
                streakDays = 0
                return
            }
            let sinceKey = ReadingSessionTiming.dayKey(for: lookbackStart, calendar: calendar)
            let activeDayKeys = try await repository.fetchActiveDayKeys(sinceDayKey: sinceKey)
            streakDays = ReadingSessionTiming.streakDays(activeDayKeys: activeDayKeys, today: now, calendar: calendar)
        } catch {
            errorMessage = String(localized: "加载阅读统计失败：\(error.localizedDescription)")
        }
    }

    static func formattedDuration(_ seconds: Int) -> String {
        guard seconds > 0 else { return String(localized: "0 分钟") }
        let hours = seconds / 3600
        let remainderMinutes = (seconds % 3600) / 60
        if hours > 0 {
            // 正好读满整点时分钟该显示 0，不套 1 分钟下限（那个下限只给"不到一分钟"用）。
            return String(localized: "\(hours) 小时 \(remainderMinutes) 分钟")
        }
        let minutes = max(1, remainderMinutes)
        return String(localized: "\(minutes) 分钟")
    }
}
