import Foundation

struct WidgetEventItem: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendar: String
}

struct WidgetTodoItem: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let date: Date
    let priorityRaw: Int
    let isCompleted: Bool
}

struct CalendarTodoWidgetSnapshot: Codable, Equatable {
    let updatedAt: Date
    let events: [WidgetEventItem]
    let todos: [WidgetTodoItem]
    let completedToday: Int
    let totalToday: Int
    let overdueCount: Int
    let lunarLabel: String?
    let festivalCountdown: String?

    init(
        updatedAt: Date,
        events: [WidgetEventItem],
        todos: [WidgetTodoItem],
        completedToday: Int,
        totalToday: Int,
        overdueCount: Int,
        lunarLabel: String? = nil,
        festivalCountdown: String? = nil
    ) {
        self.updatedAt = updatedAt
        self.events = events
        self.todos = todos
        self.completedToday = completedToday
        self.totalToday = totalToday
        self.overdueCount = overdueCount
        self.lunarLabel = lunarLabel
        self.festivalCountdown = festivalCountdown
    }

    static var defaultFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("CalendarTodo", isDirectory: true)
            .appendingPathComponent("widget-snapshot.json")
    }

    static func load(from url: URL = defaultFileURL) -> CalendarTodoWidgetSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CalendarTodoWidgetSnapshot.self, from: data)
    }

    func save(to url: URL = defaultFileURL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: [.atomic])
    }
}
