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

        // Precompute the 7 day boundaries once (O(7)).
        var dayStarts: [Date] = []
        var dayEnds: [Date] = []
        dayStarts.reserveCapacity(7)
        dayEnds.reserveCapacity(7)
        for offset in (-6...0) {
            guard let start = calendar.date(byAdding: .day, value: offset, to: todayStart),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }
            dayStarts.append(start)
            dayEnds.append(end)
        }
        guard let windowStart = dayStarts.first, let windowEnd = dayEnds.last else {
            return WeeklyInsights(days: [], totalMeetingMinutes: 0, totalFocusMinutes: 0, totalCompletedTodos: 0, totalTodos: 0)
        }

        let dayCount = dayStarts.count
        var meetingMinutes = [Int](repeating: 0, count: dayCount)
        var todoTotals = [Int](repeating: 0, count: dayCount)
        var todoCompleted = [Int](repeating: 0, count: dayCount)

        // Single pass over events inside the 7-day window.
        for event in events {
            guard !event.isAllDay, event.startDate < windowEnd, event.endDate > windowStart else { continue }
            for i in 0..<dayCount {
                let dStart = dayStarts[i]
                let dEnd = dayEnds[i]
                if event.startDate < dEnd && event.endDate > dStart {
                    let clampedStart = max(event.startDate, dStart)
                    let clampedEnd = min(event.endDate, dEnd)
                    let mins = max(0, Int(clampedEnd.timeIntervalSince(clampedStart) / 60))
                    meetingMinutes[i] += mins
                }
            }
        }

        // Single pass over todos inside the 7-day window using direct Date range lookup.
        for todo in todos {
            let d = todo.date
            guard d >= windowStart && d < windowEnd else { continue }
            for i in 0..<dayCount {
                if d >= dayStarts[i] && d < dayEnds[i] {
                    todoTotals[i] += 1
                    if todo.isCompleted { todoCompleted[i] += 1 }
                    break
                }
            }
        }

        var buckets: [DayInsightBucket] = []
        buckets.reserveCapacity(dayCount)
        var totalMeetings = 0
        var totalFocus = 0
        var totalDone = 0
        var totalTodoCount = 0

        for i in 0..<dayCount {
            let dayStart = dayStarts[i]
            let dayKey = CachedFormatters.dayKey(dayStart)
            let dayFocusMinutes = focusDailyStats[dayKey]?.totalMinutes ?? 0
            let dm = meetingMinutes[i]
            let dt = todoTotals[i]
            let dc = todoCompleted[i]

            totalMeetings += dm
            totalFocus += dayFocusMinutes
            totalDone += dc
            totalTodoCount += dt

            buckets.append(DayInsightBucket(
                id: dayKey,
                date: dayStart,
                weekdayLabel: CachedFormatters.weekday(dayStart, language: language),
                meetingMinutes: dm,
                focusMinutes: dayFocusMinutes,
                completedTodos: dc,
                totalTodos: dt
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
