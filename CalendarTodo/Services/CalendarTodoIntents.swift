import AppIntents
import Foundation

struct AddTodoIntent: AppIntent {
    static var title: LocalizedStringResource = "快速添加待办到 CalendarTodo"
    static var description = IntentDescription("使用自然语言添加一条待办事项到 CalendarTodo，自动识别时间与优先级。")

    @Parameter(title: "待办内容")
    var text: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .result(value: "空内容未添加")
        }

        let parsed = NaturalLanguageTodoParser.parse(trimmed)
        let item = TodoItem(
            title: parsed.title,
            date: parsed.date ?? Date(),
            priority: parsed.priority ?? .none
        )

        let defaults = UserDefaults.standard
        let key = "todos_data"
        var existing: [TodoItem] = []
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([TodoItem].self, from: data) {
            existing = decoded
        }
        existing.append(item)
        if let encoded = try? JSONEncoder().encode(existing) {
            defaults.set(encoded, forKey: key)
        }
        DistributedNotificationCenter.default().post(
            name: Notification.Name("com.local.CalendarTodo.ExternalTodoAdded"),
            object: nil
        )
        return .result(value: "已添加待办：\(item.title)")
    }
}

struct GetTodayAgendaIntent: AppIntent {
    static var title: LocalizedStringResource = "获取 CalendarTodo 今日概览"
    static var description = IntentDescription("返回 CalendarTodo 今日日程与待办摘要。")

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        guard let snapshot = CalendarTodoWidgetSnapshot.load() else {
            return .result(value: "暂无今日同步数据，请先打开 CalendarTodo。")
        }
        let eventLines = snapshot.events.prefix(3).map { event -> String in
            if event.isAllDay { return "• [全天] \(event.title)" }
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return "• [\(f.string(from: event.startDate))] \(event.title)"
        }
        let todoLines = snapshot.todos.filter { !$0.isCompleted }.prefix(3).map { "• \($0.title)" }
        var sections: [String] = ["今日完成 \(snapshot.completedToday)/\(snapshot.totalToday)，逾期 \(snapshot.overdueCount) 项"]
        if !eventLines.isEmpty {
            sections.append("日程：\n" + eventLines.joined(separator: "\n"))
        }
        if !todoLines.isEmpty {
            sections.append("待办：\n" + todoLines.joined(separator: "\n"))
        }
        return .result(value: sections.joined(separator: "\n\n"))
    }
}

struct CalendarTodoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTodoIntent(),
            phrases: ["在 \(.applicationName) 添加待办", "用 \(.applicationName) 记录待办"],
            shortTitle: "快速添加待办",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: GetTodayAgendaIntent(),
            phrases: ["查看 \(.applicationName) 今日安排"],
            shortTitle: "今日安排概览",
            systemImageName: "calendar"
        )
    }
}
