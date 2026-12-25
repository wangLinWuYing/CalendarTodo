import Foundation

enum TimeBlockPlanner {
    static func nextAvailableSlot(
        after referenceDate: Date = Date(),
        durationMinutes: Int = 30,
        busyEvents: [CalendarEvent],
        calendar: Calendar = .current
    ) -> DateInterval {
        let duration = TimeInterval(max(15, durationMinutes) * 60)
        var candidateStart = roundUpToQuarterHour(referenceDate, calendar: calendar)
        var candidateEnd = candidateStart.addingTimeInterval(duration)

        let timedBusy = busyEvents
            .filter { !$0.isAllDay && $0.endDate > candidateStart }
            .sorted { $0.startDate < $1.startDate }

        for event in timedBusy {
            if event.startDate >= candidateEnd {
                break
            }
            if event.endDate > candidateStart {
                candidateStart = roundUpToQuarterHour(event.endDate, calendar: calendar)
                candidateEnd = candidateStart.addingTimeInterval(duration)
            }
        }

        return DateInterval(start: candidateStart, end: candidateEnd)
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
