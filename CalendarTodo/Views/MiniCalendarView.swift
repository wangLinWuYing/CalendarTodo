import SwiftUI

struct MiniCalendarView: View {
    @EnvironmentObject var vm: AppViewModel
    @Binding var selectedDate: Date?
    @State private var displayMonth: Date = Date()

    private let calendar = Calendar.current
    private let weekdays = ["日", "一", "二", "三", "四", "五", "六"]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: prevMonth) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                Text(monthTitle)
                    .font(.system(size: 13, weight: .semibold))

                if let selectedDate, !calendar.isDateInToday(selectedDate) {
                    Button("今天") {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            displayMonth = Date()
                            self.selectedDate = Date()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                }

                Spacer()

                Button(action: nextMonth) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            let days = generateDays()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(days, id: \.self) { date in
                    let isSelected = selectedDate.map { calendar.isDate(date, inSameDayAs: $0) } ?? false
                    let isToday = calendar.isDateInToday(date)
                    let inMonth = calendar.isDate(date, equalTo: displayMonth, toGranularity: .month)
                    let hasEvents = !vm.events(on: date).isEmpty
                    let hasTodos = !vm.todos(on: date).isEmpty

                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            if isSelected {
                                selectedDate = nil
                            } else {
                                selectedDate = date
                            }
                        }
                    }) {
                        VStack(spacing: 2) {
                            ZStack {
                                if isSelected {
                                    Circle().fill(Color.accentColor).frame(width: 26, height: 26)
                                } else if isToday {
                                    Circle().stroke(Color.accentColor, lineWidth: 1.2).frame(width: 26, height: 26)
                                }
                                Text("\(calendar.component(.day, from: date))")
                                    .font(.system(size: 12, weight: isToday || isSelected ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .white : (inMonth ? .primary : .secondary.opacity(0.35)))
                            }
                            .frame(width: 26, height: 26)

                            HStack(spacing: 2) {
                                if hasEvents {
                                    Circle().fill(Color.blue).frame(width: 3.5, height: 3.5)
                                }
                                if hasTodos {
                                    Circle().fill(Color.green).frame(width: 3.5, height: 3.5)
                                }
                            }
                            .frame(height: 4)
                        }
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 16))
    }

    private var monthTitle: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy年 M月"
        return f.string(from: displayMonth)
    }

    private func prevMonth() {
        withAnimation(.easeInOut(duration: 0.18)) {
            displayMonth = calendar.date(byAdding: .month, value: -1, to: displayMonth) ?? displayMonth
        }
    }

    private func nextMonth() {
        withAnimation(.easeInOut(duration: 0.18)) {
            displayMonth = calendar.date(byAdding: .month, value: 1, to: displayMonth) ?? displayMonth
        }
    }

    private func generateDays() -> [Date] {
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: displayMonth)),
              let monthRange = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }

        let firstWeekday = calendar.component(.weekday, from: monthStart) - 1
        var days: [Date] = []

        for i in stride(from: firstWeekday - 1, through: 0, by: -1) {
            if let d = calendar.date(byAdding: .day, value: -i - 1, to: monthStart) {
                days.append(d)
            }
        }
        for i in 0..<monthRange.count {
            if let d = calendar.date(byAdding: .day, value: i, to: monthStart) {
                days.append(d)
            }
        }
        let targetCount = days.count <= 35 ? 35 : 42
        let remaining = targetCount - days.count
        if remaining > 0, let last = days.last {
            for i in 1...remaining {
                if let d = calendar.date(byAdding: .day, value: i, to: last) {
                    days.append(d)
                }
            }
        }
        return days
    }
}
