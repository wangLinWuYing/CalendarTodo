import SwiftUI

struct DayTimelineView: View {
    let events: [CalendarEvent]
    let todos: [TodoItem]
    let language: AppLanguage
    let onSelectHour: (Date) -> Void
    var onRescheduleEvent: ((CalendarEvent, Date) -> Void)? = nil

    @State private var draggingEventID: String?
    @State private var dragDeltaY: CGFloat = 0

    private let calendar = Calendar.current
    private let hourHeight: CGFloat = 46

    private var timedEvents: [CalendarEvent] {
        events.filter { !$0.isAllDay }
    }

    private var allDayEvents: [CalendarEvent] {
        events.filter(\.isAllDay)
    }

    private var dayBounds: (start: Date, end: Date) {
        let start = calendar.startOfDay(for: Date())
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return (start, end)
    }

    private func clampedSpan(for event: CalendarEvent) -> (start: Date, end: Date)? {
        let bounds = dayBounds
        let clampedStart = max(event.startDate, bounds.start)
        let clampedEnd = min(event.endDate, bounds.end)
        guard clampedEnd > clampedStart else { return nil }
        return (clampedStart, clampedEnd)
    }

    private var hourRange: ClosedRange<Int> {
        var minHour = 8
        var maxHour = 21
        let bounds = dayBounds
        for event in timedEvents {
            guard let span = clampedSpan(for: event) else { continue }
            let sh = calendar.component(.hour, from: span.start)
            let eh = span.end >= bounds.end ? 23 : calendar.component(.hour, from: span.end)
            minHour = min(minHour, sh)
            maxHour = max(maxHour, min(23, eh + 1))
        }
        return minHour...maxHour
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !allDayEvents.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("全天", "All-Day", language: language))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                    ForEach(allDayEvents) { event in
                        Text(event.title)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background((event.color.map { Color($0) } ?? Color.blue).opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            let range = hourRange
            let hours = Array(range)
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(hours, id: \.self) { hour in
                        HStack(alignment: .top, spacing: 8) {
                            Text(String(format: "%02d:00", hour))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(.secondary.opacity(0.75))
                                .frame(width: 36, alignment: .trailing)
                                .offset(y: -5)

                            VStack(spacing: 0) {
                                Divider().opacity(0.22)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                onSelectHour(dateForHour(hour))
                            }
                        }
                        .frame(height: hourHeight)
                    }
                }

                // Current time line
                if let nowY = yOffset(for: Date(), startHour: range.lowerBound, endHour: range.upperBound) {
                    HStack(spacing: 4) {
                        Circle().fill(Color.red).frame(width: 6, height: 6)
                        Rectangle().fill(Color.red.opacity(0.8)).frame(height: 1.5)
                    }
                    .padding(.leading, 40)
                    .offset(y: nowY - 3)
                }

                // Timed calendar events (supports vertical drag to reschedule in 15-min steps)
                ForEach(timedEvents) { event in
                    if let rect = blockGeometry(start: event.startDate, end: event.endDate, startHour: range.lowerBound) {
                        let baseColor = event.color.map { Color($0) } ?? Color.blue
                        let isDragging = draggingEventID == event.id
                        let offsetY = rect.top + (isDragging ? dragDeltaY : 0)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                            Text(timeRange(event))
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, minHeight: rect.height, maxHeight: rect.height, alignment: .topLeading)
                        .background(baseColor.opacity(isDragging ? 0.28 : 0.16), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2).fill(baseColor).frame(width: 3)
                        }
                        .padding(.leading, 46)
                        .padding(.trailing, 4)
                        .offset(y: max(0, offsetY))
                        .gesture(
                            DragGesture(minimumDistance: 6)
                                .onChanged { value in
                                    draggingEventID = event.id
                                    dragDeltaY = value.translation.height
                                }
                                .onEnded { value in
                                    let quarterHeight = hourHeight / 4.0
                                    let snappedQuarters = Int((value.translation.height / quarterHeight).rounded())
                                    draggingEventID = nil
                                    dragDeltaY = 0
                                    if snappedQuarters != 0,
                                       let newStart = calendar.date(byAdding: .minute, value: snappedQuarters * 15, to: event.startDate) {
                                        onRescheduleEvent?(event, newStart)
                                    }
                                }
                        )
                    }
                }

                // Timed todos as compact markers
                ForEach(todos.filter { !$0.isCompleted }) { todo in
                    if let y = yOffset(for: todo.date, startHour: range.lowerBound, endHour: range.upperBound) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(.green)
                            Text(todo.title)
                                .font(.system(size: 10, weight: .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.14), in: Capsule())
                        .padding(.leading, 52)
                        .offset(y: max(0, y - 10))
                    }
                }
            }
            .padding(.top, 6)
        }
    }

    private func dateForHour(_ hour: Int) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = 0
        return calendar.date(from: comps) ?? Date()
    }

    private func yOffset(for date: Date, startHour: Int, endHour: Int) -> CGFloat? {
        let h = calendar.component(.hour, from: date)
        let m = calendar.component(.minute, from: date)
        guard h >= startHour && h <= endHour else { return nil }
        return (CGFloat(h - startHour) + CGFloat(m) / 60.0) * hourHeight
    }

    private func blockGeometry(start: Date, end: Date, startHour: Int) -> (top: CGFloat, height: CGFloat)? {
        let bounds = dayBounds
        let clampedStart = max(start, bounds.start)
        let clampedEnd = min(end, bounds.end)
        guard clampedEnd > clampedStart else { return nil }
        let sh = calendar.component(.hour, from: clampedStart)
        let sm = calendar.component(.minute, from: clampedStart)
        let top = max(0, (CGFloat(sh - startHour) + CGFloat(sm) / 60.0) * hourHeight)
        let mins = max(25, clampedEnd.timeIntervalSince(clampedStart) / 60.0)
        let height = max(26, CGFloat(mins) / 60.0 * hourHeight)
        return (top, height)
    }

    private func timeRange(_ event: CalendarEvent) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "\(f.string(from: event.startDate)) - \(f.string(from: event.endDate))"
    }
}
