import SwiftUI

struct UpcomingTab: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @State private var showMiniCalendar = true
    @State private var selectedDate: Date?
    @State private var showAddForDate = false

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
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInTomorrow(date) { return "明天" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: date)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showMiniCalendar.toggle() } }) {
                        HStack(spacing: 5) {
                            Image(systemName: "calendar")
                                .font(.system(size: 11, weight: .semibold))
                            Text(showMiniCalendar ? "收起月历" : "展开月历")
                                .font(.system(size: 12, weight: .medium))
                            Image(systemName: showMiniCalendar ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(.accentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.accentColor.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if selectedDate != nil {
                        Button("返回未来 7 天") {
                            withAnimation { selectedDate = nil }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                    }
                }

                if settings.worldClockEnabled {
                    WorldClockStrip()
                }

                if showMiniCalendar {
                    MiniCalendarView(selectedDate: $selectedDate)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let selectedDate {
                    selectedDaySection(for: selectedDate)
                } else {
                    upcomingSevenDaysSection
                }

                Spacer(minLength: 56)
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
        }
        .sheet(isPresented: $showAddForDate) {
            AddTodoView(isPresented: $showAddForDate, initialDate: selectedDate ?? Date())
                .environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showAddForDate = false
        }
    }

    @ViewBuilder
    private func selectedDaySection(for date: Date) -> some View {
        let dayEvents = vm.events(on: date)
        let dayTodos = vm.todos(on: date)

        HStack {
            Text(dayLabel(date))
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Button(action: { showAddForDate = true }) {
                Label("添加当日待办", systemImage: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.accentColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.accentColor.opacity(0.1), in: Capsule())
            }
            .buttonStyle(.plain)
        }

        if dayEvents.isEmpty && dayTodos.isEmpty {
            EmptyState(icon: "calendar", text: "当天没有安排", detail: "点击上方按钮可直接添加当日待办")
        } else {
            ForEach(dayEvents) { EventRow(event: $0) }
            ForEach(dayTodos) { TodoDetailRow(item: $0) }
        }
    }

    @ViewBuilder
    private var upcomingSevenDaysSection: some View {
        if days.isEmpty {
            EmptyState(icon: "calendar.badge.checkmark", text: "未来 7 天没有安排", detail: "这里会同时显示系统日历和未完成待办")
        } else {
            TipStrip(icon: "calendar.day.timeline.left", text: "未来 7 天已合并日程和待办，点击日程可展开详情")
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
    }
}
