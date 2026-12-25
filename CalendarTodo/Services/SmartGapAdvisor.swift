import Foundation

struct GapRecommendation: Equatable {
    let gap: DateInterval
    let todo: TodoItem
    let suggestedMinutes: Int

    var gapMinutes: Int {
        max(0, Int(gap.duration / 60))
    }

    static func == (lhs: GapRecommendation, rhs: GapRecommendation) -> Bool {
        lhs.gap == rhs.gap && lhs.todo.id == rhs.todo.id && lhs.suggestedMinutes == rhs.suggestedMinutes
    }
}

enum SmartGapAdvisor {
    static func recommend(
        events: [CalendarEvent],
        todos: [TodoItem],
        now: Date = Date(),
        workdayEndHour: Int = 22,
        calendar: Calendar = .current
    ) -> GapRecommendation? {
        let incompleteTodos = todos
            .filter { !$0.isCompleted }
            .sorted { a, b in
                if a.priority.rawValue != b.priority.rawValue {
                    return a.priority.rawValue > b.priority.rawValue
                }
                return a.date < b.date
            }
        guard let topTodo = incompleteTodos.first else { return nil }

        let todayStart = calendar.startOfDay(for: now)
        guard let workdayEnd = calendar.date(bySettingHour: workdayEndHour, minute: 0, second: 0, of: todayStart),
              workdayEnd > now.addingTimeInterval(30 * 60) else {
            return nil
        }

        let startCursor = roundUpToQuarterHour(now, calendar: calendar)
        let timedBusy = events
            .filter { !$0.isAllDay && $0.endDate > startCursor && $0.startDate < workdayEnd }
            .sorted { $0.startDate < $1.startDate }

        var cursor = startCursor
        var foundGap: DateInterval?

        for event in timedBusy {
            if event.startDate > cursor {
                let gapDuration = event.startDate.timeIntervalSince(cursor)
                if gapDuration >= 30 * 60 {
                    foundGap = DateInterval(start: cursor, end: event.startDate)
                    break
                }
            }
            if event.endDate > cursor {
                cursor = roundUpToQuarterHour(event.endDate, calendar: calendar)
            }
        }

        if foundGap == nil && workdayEnd.timeIntervalSince(cursor) >= 30 * 60 {
            let capEnd = min(workdayEnd, cursor.addingTimeInterval(90 * 60))
            foundGap = DateInterval(start: cursor, end: capEnd)
        }

        guard let gap = foundGap else { return nil }
        let minutes = Int(gap.duration / 60)
        let suggested = minutes >= 60 ? 60 : 30
        return GapRecommendation(gap: gap, todo: topTodo, suggestedMinutes: suggested)
    }

    private static func roundUpToQuarterHour(_ date: Date, calendar: Calendar) -> Date {
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let minute = comps.minute ?? 0
        let second = comps.second ?? 0
        let remainder = minute % 15
        let addMinutes = (remainder == 0 && second == 0) ? 0 : (15 - remainder)
        var clean = DateComponents()
        clean.year = comps.year
        clean.month = comps.month
        clean.day = comps.day
        clean.hour = comps.hour
        clean.minute = minute
        clean.second = 0
        let floored = calendar.date(from: clean) ?? date
        return calendar.date(byAdding: .minute, value: addMinutes, to: floored) ?? date
    }
}
