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
}

struct CalendarEvent: Identifiable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendar: String
    let color: CGColor?
}
