import SwiftUI

struct TodayTab: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var focusTimer: FocusTimerManager
    @State private var showAddEvent = false

    private var events: [CalendarEvent] { vm.eventsToday() }
    private var todos: [TodoItem] { vm.todosToday() }
    private var overdue: [TodoItem] { vm.todosOverdue() }
    private var nextEvent: CalendarEvent? { events.filter { !$0.isAllDay && $0.startDate >= Date() }.first }
    private var nextTodo: TodoItem? { todos.filter { !$0.isCompleted && $0.date >= Date() }.sorted { $0.date < $1.date }.first }
    private var done: Int { todos.filter { $0.isCompleted }.count }
    private var progress: Double { todos.isEmpty ? 0 : Double(done) / Double(todos.count) }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                if vm.calendarAccess.needsAttention || vm.remindersAccess.needsAttention {
                    CalendarPermissionCard()
                }
                TodaySummaryCard(
                    events: events.count,
                    done: done,
                    total: todos.count,
                    overdue: overdue.count,
                    progress: progress,
                    focusStats: focusTimer.todayStats
                )
                if nextEvent != nil || nextTodo != nil {
                    NextFocusCard(event: nextEvent, todo: nextTodo)
                }
                if !overdue.isEmpty {
                    SectionLabel(text: "已逾期", icon: "exclamationmark.circle", color: .red)
                    ForEach(overdue.prefix(3)) { TodoDetailRow(item: $0) }
                }
                HStack {
                    SectionLabel(text: "日程", icon: "calendar", color: .blue)
                    Spacer()
                    Button(action: { showAddEvent = true }) {
                        Label("新建日程", systemImage: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.blue)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue.opacity(0.09), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                if !events.isEmpty {
                    ForEach(events) { EventRow(event: $0) }
                }
                if !todos.isEmpty {
                    SectionLabel(text: "待办", icon: "checkmark.circle", color: .green)
                    ForEach(todos) { TodoDetailRow(item: $0) }
                }
                if events.isEmpty && todos.isEmpty && overdue.isEmpty {
                    EmptyState(icon: "sparkles", text: "今天没有安排")
                }
                Spacer(minLength: 56)
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
        }
        .sheet(isPresented: $showAddEvent) {
            AddEventView(isPresented: $showAddEvent).environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showAddEvent = false
        }
    }
}

struct TodaySummaryCard: View {
    let events: Int
    let done: Int
    let total: Int
    let overdue: Int
    let progress: Double
    var focusStats: FocusDayStats = FocusDayStats()

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.1), lineWidth: 4)
                Circle().trim(from: 0, to: progress)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut, value: progress)
                Text(total == 0 ? "0" : "\(Int(progress * 100))")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
            }.frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(total == 0 ? "今天清单为空" : "完成 \(done)/\(total)")
                    .font(.system(size: 17, weight: .semibold))
                Text("\(events) 个日程 · \(overdue) 个逾期")
                    .font(.system(size: 14))
                    .foregroundColor(overdue > 0 ? .red : .secondary)
                if focusStats.sessions > 0 {
                    Text("🍅 今日专注 \(focusStats.sessions) 次 · \(focusStats.totalMinutes) 分钟")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.orange)
                }
            }
            Spacer()
        }
        .padding(16)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct CalendarPermissionCard: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.orange)
                .frame(width: 32, height: 32)
                .background(Color.orange.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("日历和待办还没准备好")
                    .font(.system(size: 14, weight: .semibold))
                Text(statusText)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button(action: { vm.refreshAll() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.orange)
                    .frame(width: 34, height: 34)
            }.buttonStyle(.plain).contentShape(Circle())
        }
        .padding(14)
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private var statusText: String {
        if vm.calendarAccess.needsAttention { return vm.calendarAccess.message }
        if vm.remindersAccess.needsAttention { return vm.remindersAccess.message(subject: "提醒事项") }
        return "已同步系统日历和提醒事项"
    }
}

struct NextFocusCard: View {
    let event: CalendarEvent?
    let todo: TodoItem?

    private var title: String {
        if let event, let todo {
            return event.startDate <= todo.date ? event.title : todo.title
        }
        return event?.title ?? todo?.title ?? ""
    }

    private var subtitle: String {
        if let event, let todo {
            return event.startDate <= todo.date ? "下一个日程 · \(time(event.startDate))" : "下一个待办 · \(time(todo.date))"
        }
        if let event { return "下一个日程 · \(time(event.startDate))" }
        if let todo { return "下一个待办 · \(time(todo.date))" }
        return ""
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "scope")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.blue)
                .frame(width: 32, height: 32)
                .background(Color.blue.opacity(0.1), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.blue.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
    }

    private func time(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}
