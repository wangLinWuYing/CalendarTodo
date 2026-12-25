import SwiftUI

struct UpcomingTab: View {
    @EnvironmentObject var vm: AppViewModel

    private var groupedEvents: [Date: [CalendarEvent]] {
        let cal = Calendar.current
        var dict: [Date: [CalendarEvent]] = [:]
        for e in vm.eventsUpcoming() {
            let day = cal.startOfDay(for: e.startDate)
            dict[day, default: []].append(e)
        }
        return dict
    }

    private var groupedTodos: [Date: [TodoItem]] {
        let cal = Calendar.current
        var dict: [Date: [TodoItem]] = [:]
        for item in vm.todosUpcoming() {
            let day = cal.startOfDay(for: item.date)
            dict[day, default: []].append(item)
        }
        return dict
    }

    private var days: [Date] {
        Set(groupedEvents.keys).union(groupedTodos.keys).sorted()
    }

    private func dayLabel(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInTomorrow(date) { return "明天" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: date)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                if days.isEmpty {
                    EmptyState(icon: "calendar.badge.checkmark", text: "未来 7 天没有安排", detail: "这里会同时显示系统日历和未完成待办")
                } else {
                    TipStrip(icon: "calendar.day.timeline.left", text: "未来 7 天已合并日程和待办，方便提前扫一眼")
                    ForEach(days, id: \.self) { day in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(dayLabel(day))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text("\((groupedEvents[day] ?? []).count) 日程 · \((groupedTodos[day] ?? []).count) 待办")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary.opacity(0.75))
                            }
                            .padding(.horizontal, 4)
                            ForEach(groupedEvents[day] ?? []) { EventRow(event: $0) }
                            ForEach(groupedTodos[day] ?? []) { TodoDetailRow(item: $0) }
                        }
                    }
                }
                Spacer(minLength: 56)
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
        }
    }
}
