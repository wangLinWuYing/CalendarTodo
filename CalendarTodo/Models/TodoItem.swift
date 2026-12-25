import Foundation
import SwiftUI

enum Priority: Int, Codable, CaseIterable {
    case none = 0, low = 1, medium = 2, high = 3

    var label: String { ["", "低", "中", "高"][rawValue] }
    var color: Color { [.clear, .blue, .orange, .red][rawValue] }
    var icon: String { ["", "arrow.down", "minus", "arrow.up"][rawValue] }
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
}

struct CalendarEvent: Identifiable {
    let id: String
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
