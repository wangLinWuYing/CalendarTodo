import SwiftUI
import WidgetKit

struct CalendarTodoEntry: TimelineEntry {
    let date: Date
    let snapshot: CalendarTodoWidgetSnapshot
}

struct CalendarTodoTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarTodoEntry {
        CalendarTodoEntry(date: Date(), snapshot: Self.sampleSnapshot)
    }

    func getSnapshot(in context: Context, completion: @escaping (CalendarTodoEntry) -> Void) {
        let snapshot = CalendarTodoWidgetSnapshot.load() ?? Self.sampleSnapshot
        completion(CalendarTodoEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarTodoEntry>) -> Void) {
        let now = Date()
        let snapshot = CalendarTodoWidgetSnapshot.load() ?? CalendarTodoWidgetSnapshot(
            updatedAt: now,
            events: [],
            todos: [],
            completedToday: 0,
            totalToday: 0,
            overdueCount: 0
        )
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [CalendarTodoEntry(date: now, snapshot: snapshot)], policy: .after(nextRefresh)))
    }

    private static var sampleSnapshot: CalendarTodoWidgetSnapshot {
        let now = Date()
        return CalendarTodoWidgetSnapshot(
            updatedAt: now,
            events: [
                WidgetEventItem(id: "s1", title: "产品需求评审", startDate: now.addingTimeInterval(1800), endDate: now.addingTimeInterval(5400), isAllDay: false, calendar: "工作")
            ],
            todos: [
                WidgetTodoItem(id: UUID(), title: "整理本周工作周报", date: now, priorityRaw: 3, isCompleted: false),
                WidgetTodoItem(id: UUID(), title: "回复设计方案确认", date: now, priorityRaw: 2, isCompleted: false)
            ],
            completedToday: 2,
            totalToday: 4,
            overdueCount: 0
        )
    }
}

struct CalendarTodoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarTodoEntry

    private var snap: CalendarTodoWidgetSnapshot { entry.snapshot }

    var body: some View {
        Group {
            if family == .systemSmall {
                smallLayout
            } else {
                mediumLayout
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.date, format: .dateTime.locale(Locale(identifier: "zh_CN")).month().day())
                    .font(.system(size: 13, weight: .bold))
                Spacer()
                Text("\(snap.completedToday)/\(snap.totalToday)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.accentColor)
            }

            if let nextEvent = snap.events.first(where: { !$0.isAllDay && $0.endDate > entry.date }) ?? snap.events.first {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timeLabel(nextEvent))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.blue)
                    Text(nextEvent.title)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                }
                .padding(7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            let pending = snap.todos.filter { !$0.isCompleted }.prefix(2)
            if pending.isEmpty {
                Text("今日待办已清空")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } else {
                ForEach(Array(pending)) { item in
                    HStack(spacing: 5) {
                        Circle().stroke(Color.accentColor, lineWidth: 1.2).frame(width: 8, height: 8)
                        Text(item.title)
                            .font(.system(size: 11))
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(2)
    }

    private var mediumLayout: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.blue)
                    Text("今日日程")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                }

                if snap.events.isEmpty {
                    Text("今天没有日程")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                } else {
                    ForEach(snap.events.prefix(3)) { event in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(event.title)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            Text(timeLabel(event))
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.green)
                    Text("待办 \(snap.completedToday)/\(snap.totalToday)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                }

                let pending = snap.todos.filter { !$0.isCompleted }.prefix(3)
                if pending.isEmpty {
                    Text("暂无待完成事项")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                } else {
                    ForEach(Array(pending)) { item in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(priorityColor(item.priorityRaw))
                                .frame(width: 6, height: 6)
                            Text(item.title)
                                .font(.system(size: 12))
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(2)
    }

    private func timeLabel(_ event: WidgetEventItem) -> String {
        if event.isAllDay { return "全天" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: event.startDate)
    }

    private func priorityColor(_ raw: Int) -> Color {
        switch raw {
        case 3: return .red
        case 2: return .orange
        case 1: return .blue
        default: return .secondary.opacity(0.5)
        }
    }
}

@main
struct CalendarTodoWidgetBundle: WidgetBundle {
    var body: some Widget {
        CalendarTodoWidget()
    }
}

struct CalendarTodoWidget: Widget {
    let kind: String = "CalendarTodoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CalendarTodoTimelineProvider()) { entry in
            CalendarTodoWidgetView(entry: entry)
        }
        .configurationDisplayName("CalendarTodo 今日概览")
        .description("在桌面一览今日系统日程与待办进度。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
