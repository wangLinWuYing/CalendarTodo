import Foundation

struct DayInsightBucket: Identifiable, Equatable {
    let id: String
    let date: Date
    let weekdayLabel: String
    let meetingMinutes: Int
    let focusMinutes: Int
    let completedTodos: Int
    let totalTodos: Int
}

struct WeeklyInsights: Equatable {
    let days: [DayInsightBucket]
    let totalMeetingMinutes: Int
    let totalFocusMinutes: Int
    let totalCompletedTodos: Int
    let totalTodos: Int

    var completionRate: Double {
        totalTodos == 0 ? 0 : Double(totalCompletedTodos) / Double(totalTodos)
    }

    var busiestDay: DayInsightBucket? {
        days.max { ($0.meetingMinutes + $0.focusMinutes) < ($1.meetingMinutes + $1.focusMinutes) }
    }
}

enum TimeInsightsAnalyzer {
    static func weeklySummary(
        events: [CalendarEvent],
        todos: [TodoItem],
        focusDailyStats: [String: FocusDayStats],
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        language: AppLanguage = .zh
    ) -> WeeklyInsights {
        let todayStart = calendar.startOfDay(for: referenceDate)
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = language.locale
        weekdayFormatter.dateFormat = language.isEnglish ? "EEE" : "E"

        var buckets: [DayInsightBucket] = []
        var totalMeetings = 0
        var totalFocus = 0
        var totalDone = 0
        var totalTodoCount = 0

        for offset in (-6...0) {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: todayStart),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { continue }

            let dayKey = FocusTimerManager.dayKey(for: dayStart)
            let dayMeetingMinutes = events
                .filter { !$0.isAllDay && $0.startDate < dayEnd && $0.endDate > dayStart }
                .reduce(0) { acc, event in
                    let clampedStart = max(event.startDate, dayStart)
                    let clampedEnd = min(event.endDate, dayEnd)
                    let mins = max(0, Int(clampedEnd.timeIntervalSince(clampedStart) / 60))
                    return acc + mins
                }

            let dayFocusMinutes = focusDailyStats[dayKey]?.totalMinutes ?? 0
            let dayTodos = todos.filter { calendar.isDate($0.date, inSameDayAs: dayStart) }
            let dayCompleted = dayTodos.filter(\.isCompleted).count

            totalMeetings += dayMeetingMinutes
            totalFocus += dayFocusMinutes
            totalDone += dayCompleted
            totalTodoCount += dayTodos.count

            buckets.append(DayInsightBucket(
                id: dayKey,
                date: dayStart,
                weekdayLabel: weekdayFormatter.string(from: dayStart),
                meetingMinutes: dayMeetingMinutes,
                focusMinutes: dayFocusMinutes,
                completedTodos: dayCompleted,
                totalTodos: dayTodos.count
            ))
        }

        return WeeklyInsights(
            days: buckets,
            totalMeetingMinutes: totalMeetings,
            totalFocusMinutes: totalFocus,
            totalCompletedTodos: totalDone,
            totalTodos: totalTodoCount
        )
    }

    static func formatDuration(_ minutes: Int, language: AppLanguage = .zh) -> String {
        if minutes < 60 {
            return language.isEnglish ? "\(minutes)m" : "\(minutes) 分钟"
        }
        let h = minutes / 60
        let m = minutes % 60
        if m == 0 {
            return language.isEnglish ? "\(h)h" : "\(h) 小时"
        }
        return language.isEnglish ? "\(h)h \(m)m" : "\(h)h \(m)m"
    }
}
