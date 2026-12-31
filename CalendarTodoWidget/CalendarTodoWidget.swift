import AppIntents
import SwiftUI
import WidgetKit

struct CompleteTodoWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "在桌面小组件完成待办"
    static var description = IntentDescription("勾选完成指定的 CalendarTodo 待办事项。")

    @Parameter(title: "待办 ID")
    var todoID: String

    init() {}

    init(todoID: String) {
        self.todoID = todoID
    }

    func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: todoID),
              let snapshot = CalendarTodoWidgetSnapshot.load() else {
            return .result()
        }

        let updatedTodos = snapshot.todos.map { item -> WidgetTodoItem in
            guard item.id == uuid else { return item }
            return WidgetTodoItem(
                id: item.id,
                title: item.title,
                date: item.date,
                priorityRaw: item.priorityRaw,
                isCompleted: !item.isCompleted
            )
        }
        let completedCount = updatedTodos.filter(\.isCompleted).count
        let updated = CalendarTodoWidgetSnapshot(
            updatedAt: Date(),
            events: snapshot.events,
            todos: updatedTodos,
            completedToday: completedCount,
            totalToday: snapshot.totalToday,
            overdueCount: snapshot.overdueCount,
            lunarLabel: snapshot.lunarLabel,
            festivalCountdown: snapshot.festivalCountdown
        )
        updated.save()

        DistributedNotificationCenter.default().post(
            name: Notification.Name("com.local.CalendarTodo.WidgetToggleTodo"),
            object: todoID
        )
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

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
            overdueCount: 0,
            lunarLabel: "冬月廿三 · 素瓷日签",
            festivalCountdown: "距春节 28 天"
        )
    }
}

struct CalendarTodoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: CalendarTodoEntry

    private static let amberPersimmon = Color(red: 0.875, green: 0.420, blue: 0.153)
    private static let pineJade = Color(red: 0.118, green: 0.549, blue: 0.463)
    private static let porcelainSurface = Color(red: 0.969, green: 0.961, blue: 0.941)
    private static let inkSurface = Color(red: 0.106, green: 0.110, blue: 0.118)

    private var snap: CalendarTodoWidgetSnapshot { entry.snapshot }
    private var widgetBackground: Color {
        colorScheme == .dark ? Self.inkSurface : Self.porcelainSurface
    }

    var body: some View {
        Group {
            if family == .systemSmall {
                smallLayout
            } else {
                mediumLayout
            }
        }
        .tint(Self.amberPersimmon)
        .widgetURL(URL(string: "calendartodo://today"))
        .containerBackground(widgetBackground, for: .widget)
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(Self.amberPersimmon)
                    .frame(width: 7, height: 7)
                Text(entry.date, format: .dateTime.locale(Locale(identifier: "zh_CN")).month().day())
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("\(snap.completedToday)/\(snap.totalToday)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(Self.amberPersimmon)
            }

            if let lunar = snap.lunarLabel, !lunar.isEmpty {
                HStack(spacing: 4) {
                    Text(lunar)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let countdown = snap.festivalCountdown {
                        Text(countdown)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(Self.amberPersimmon)
                            .lineLimit(1)
                    }
                }
            }

            if let nextEvent = snap.events.first(where: { !$0.isAllDay && $0.endDate > entry.date }) ?? snap.events.first {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timeLabel(nextEvent))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Self.amberPersimmon)
                    Text(nextEvent.title)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                }
                .padding(7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Self.amberPersimmon.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            }

            let pending = snap.todos.filter { !$0.isCompleted }.prefix(2)
            if pending.isEmpty {
                Text("今日待办已清空")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } else {
                ForEach(Array(pending)) { item in
                    Button(intent: CompleteTodoWidgetIntent(todoID: item.id.uuidString)) {
                        HStack(spacing: 5) {
                            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11))
                                .foregroundColor(.accentColor)
                            Text(item.title)
                                .font(.system(size: 11))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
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
                    Circle()
                        .fill(Self.amberPersimmon)
                        .frame(width: 7, height: 7)
                    Text(entry.date, format: .dateTime.locale(Locale(identifier: "zh_CN")).month().day())
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.primary)
                    if let lunar = snap.lunarLabel, !lunar.isEmpty {
                        Text(lunar)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                if let countdown = snap.festivalCountdown {
                    Text(countdown)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Self.amberPersimmon)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Self.amberPersimmon.opacity(0.11), in: Capsule())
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
                        .foregroundColor(Self.pineJade)
                    Text("待办 \(snap.completedToday)/\(snap.totalToday)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.primary)
                }

                let pending = snap.todos.filter { !$0.isCompleted }.prefix(3)
                if pending.isEmpty {
                    Text("暂无待完成事项")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                } else {
                    ForEach(Array(pending)) { item in
                        Button(intent: CompleteTodoWidgetIntent(todoID: item.id.uuidString)) {
                            HStack(spacing: 5) {
                                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 11))
                                    .foregroundColor(priorityColor(item.priorityRaw))
                                Text(item.title)
                                    .font(.system(size: 12))
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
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
        default: return .secondary.opacity(0.6)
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
        .description("在桌面一览今日系统日程与待办，并支持直接勾选完成。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
