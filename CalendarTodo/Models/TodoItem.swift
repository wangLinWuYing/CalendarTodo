import Foundation
import SwiftUI

enum Priority: Int, Codable, CaseIterable {
    case none = 0, low = 1, medium = 2, high = 3

    var label: String { ["", "低", "中", "高"][rawValue] }
    var color: Color { [.clear, .blue, .orange, .red][rawValue] }
    var icon: String { ["", "arrow.down", "minus", "arrow.up"][rawValue] }
}

enum RecurrenceRuleOption: String, Codable, CaseIterable, Identifiable {
    case none
    case daily
    case weekdays
    case weekly
    case monthly

    var id: String { rawValue }

    func label(language: AppLanguage = .zh) -> String {
        switch self {
        case .none: return L10n.t("不重复", "None", language: language)
        case .daily: return L10n.t("每天", "Daily", language: language)
        case .weekdays: return L10n.t("工作日", "Weekdays", language: language)
        case .weekly: return L10n.t("每周", "Weekly", language: language)
        case .monthly: return L10n.t("每月", "Monthly", language: language)
        }
    }
}

struct TodoItem: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var notes: String = ""
    var date: Date
    var priority: Priority = .none
    var isCompleted: Bool = false
    var createdAt: Date = Date()
    var reminderIdentifier: String?
    var listIdentifier: String?
    var listTitle: String?
    var recurrence: RecurrenceRuleOption = .none

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        date: Date,
        priority: Priority = .none,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        reminderIdentifier: String? = nil,
        listIdentifier: String? = nil,
        listTitle: String? = nil,
        recurrence: RecurrenceRuleOption = .none
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.date = date
        self.priority = priority
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.reminderIdentifier = reminderIdentifier
        self.listIdentifier = listIdentifier
        self.listTitle = listTitle
        self.recurrence = recurrence
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        date = try c.decode(Date.self, forKey: .date)
        priority = try c.decodeIfPresent(Priority.self, forKey: .priority) ?? .none
        isCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        reminderIdentifier = try c.decodeIfPresent(String.self, forKey: .reminderIdentifier)
        listIdentifier = try c.decodeIfPresent(String.self, forKey: .listIdentifier)
        listTitle = try c.decodeIfPresent(String.self, forKey: .listTitle)
        recurrence = try c.decodeIfPresent(RecurrenceRuleOption.self, forKey: .recurrence) ?? .none
    }
}

struct CalendarEvent: Identifiable {
    let id: String
    let eventIdentifier: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendar: String
    let calendarIdentifier: String
    let color: CGColor?
    let location: String
    let notes: String
    let url: URL?

    init(
        id: String,
        eventIdentifier: String? = nil,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendar: String,
        calendarIdentifier: String = "",
        color: CGColor? = nil,
        location: String = "",
        notes: String = "",
        url: URL? = nil
    ) {
        self.id = id
        self.eventIdentifier = eventIdentifier ?? id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendar = calendar
        self.calendarIdentifier = calendarIdentifier
        self.color = color
        self.location = location
        self.notes = notes
        self.url = url
    }
}

struct CalendarSourceInfo: Identifiable, Hashable {
    let id: String
    let title: String
    let colorHex: String?
}

struct ReminderListInfo: Identifiable, Hashable {
    let id: String
    let title: String
}
