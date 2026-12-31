import AppKit
import SwiftUI

struct TodayTab: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var focusTimer: FocusTimerManager
    @State private var viewMode = 0 // 0: list, 1: timeline
    @State private var showAddEvent = false
    @State private var showAddProjectTodo = false
    @State private var eventInitialDate = Date()
    @State private var copiedReport = false

    private var events: [CalendarEvent] { vm.eventsToday() }
    private var todos: [TodoItem] { vm.todosToday() }
    private var overdue: [TodoItem] { vm.todosOverdue() }
    private var nextEvent: CalendarEvent? { events.filter { !$0.isAllDay && $0.startDate >= Date() }.first }
    private var nextTodo: TodoItem? { todos.filter { !$0.isCompleted && $0.date >= Date() }.sorted { $0.date < $1.date }.first }
    private var gapSuggestion: GapRecommendation? {
        SmartGapAdvisor.recommend(events: events, todos: todos.isEmpty ? vm.todosPending() : todos)
    }
    private var done: Int { todos.filter { $0.isCompleted }.count }
    private var progress: Double { todos.isEmpty ? 0 : Double(done) / Double(todos.count) }
    private var lang: AppLanguage { settings.language }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 12) {
                if vm.calendarAccess.needsAttention || vm.remindersAccess.needsAttention {
                    CalendarPermissionCard()
                }

                if settings.showChineseCalendar && !lang.isEnglish {
                    HStack(spacing: 6) {
                        Image(systemName: "leaf")
                            .font(.system(size: 10.5))
                            .foregroundColor(Color(red: 0.118, green: 0.549, blue: 0.463))
                        Text(ChineseCalendarHelper.todayBannerText())
                            .font(.system(size: 11.5))
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                if let activeProject = vm.activeSuiteProjectName, !activeProject.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Color(red: 0.875, green: 0.420, blue: 0.153))
                        Button {
                            SuiteBridge.openWorkbench(projectName: activeProject)
                        } label: {
                            HStack(spacing: 3) {
                                Text(L10n.t("工作台：\(activeProject)", "Workbench: \(activeProject)", language: lang))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .help(L10n.t("在素序工作台打开此项目", "Open project in Personal Workbench", language: lang))
                        Spacer()
                        Button(L10n.t("+ 待办", "+ Todo", language: lang)) {
                            showAddProjectTodo = true
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color(red: 0.875, green: 0.420, blue: 0.153))
                        Button {
                            withAnimation { vm.activeSuiteProjectName = nil }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.875, green: 0.420, blue: 0.153).opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                if let undo = vm.lastBatchUndo {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .foregroundColor(Color(red: 0.875, green: 0.420, blue: 0.153))
                        Text(undo.summary)
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Button(L10n.t("撤销", "Undo", language: lang)) {
                            withAnimation { _ = vm.undoLastBatchReschedule() }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color(red: 0.875, green: 0.420, blue: 0.153), in: Capsule())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.875, green: 0.420, blue: 0.153).opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                TodaySummaryCard(
                    events: events.count,
                    done: done,
                    total: todos.count,
                    overdue: overdue.count,
                    progress: progress,
                    focusStats: focusTimer.todayStats,
                    language: lang,
                    copiedReport: copiedReport,
                    onCopyReport: copyDailyReport,
                    onCopyPlainChatReport: copyDailyPlainChatReport,
                    onCopyFreeSlotsPolite: { copyFreeSlots(tone: .polite) },
                    onCopyFreeSlotsConcise: { copyFreeSlots(tone: .concise) }
                )

                if !focusTimer.isActive {
                    let focusLabel = vm.activeSuiteProjectName?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let targetTitle = (focusLabel?.isEmpty == false) ? focusLabel! : L10n.t("自由专注", "Quick Focus", language: lang)
                    HStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.system(size: 11))
                            .foregroundColor(Color(red: 0.875, green: 0.420, blue: 0.153))
                        Text(focusLabel?.isEmpty == false
                             ? L10n.t("快速专注「\(focusLabel!)」", "Focus: \(focusLabel!)", language: lang)
                             : L10n.t("一键开启专注", "Quick Focus", language: lang))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        ForEach([15, 25, 45], id: \.self) { mins in
                            Button(L10n.t("\(mins)分", "\(mins)m", language: lang)) {
                                focusTimer.startQuickFocus(title: targetTitle, durationMinutes: mins)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Color(red: 0.875, green: 0.420, blue: 0.153))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color(red: 0.875, green: 0.420, blue: 0.153).opacity(0.11), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                HStack {
                    Picker("", selection: $viewMode) {
                        Text(L10n.t("列表", "List", language: lang)).tag(0)
                        Text(L10n.t("时间轴", "Timeline", language: lang)).tag(1)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)

                    Spacer()

                    Button(action: {
                        eventInitialDate = Date()
                        showAddEvent = true
                    }) {
                        Label(L10n.t("新建日程", "New Event", language: lang), systemImage: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.blue)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.blue.opacity(0.09), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if viewMode == 1 {
                    DayTimelineView(
                        events: events,
                        todos: todos,
                        language: lang,
                        onSelectHour: { hourDate in
                            eventInitialDate = hourDate
                            showAddEvent = true
                        },
                        onRescheduleEvent: { event, newStart in
                            withAnimation { _ = vm.rescheduleCalendarEvent(id: event.id, newStart: newStart) }
                        }
                    )
                } else {
                    if let suggestion = gapSuggestion {
                        SmartGapCard(
                            recommendation: suggestion,
                            language: lang,
                            onSchedule: {
                                vm.scheduleTimeBlock(for: suggestion.todo, start: suggestion.gap.start, durationMinutes: suggestion.suggestedMinutes)
                            },
                            onFocus: {
                                withAnimation(.spring(response: 0.28)) {
                                    focusTimer.start(todo: suggestion.todo, durationMinutes: settings.defaultFocusMinutes)
                                }
                            }
                        )
                    }
                    if nextEvent != nil || nextTodo != nil {
                        NextFocusCard(event: nextEvent, todo: nextTodo)
                    }
                    if !overdue.isEmpty {
                        HStack(spacing: 6) {
                            SectionLabel(text: L10n.t("已逾期", "Overdue", language: lang), icon: "exclamationmark.circle", color: .red)
                            Spacer()
                            Button(L10n.t("顺延今天", "Move Today", language: lang)) {
                                withAnimation { _ = vm.postponeOverdueTodos(dayOffset: 0, hour: 18) }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.orange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.orange.opacity(0.12), in: Capsule())

                            Button(L10n.t("推迟明天", "Tomorrow", language: lang)) {
                                withAnimation { _ = vm.postponeOverdueTodos(dayOffset: 1, hour: 9) }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                        ForEach(overdue.prefix(3)) { TodoDetailRow(item: $0) }
                    }
                    if !events.isEmpty {
                        SectionLabel(text: L10n.t("日程", "Events", language: lang), icon: "calendar", color: .blue)
                        ForEach(events) { EventRow(event: $0) }
                    }
                    if !todos.isEmpty {
                        HStack(spacing: 6) {
                            SectionLabel(text: L10n.t("待办", "Todos", language: lang), icon: "checkmark.circle", color: .green)
                            Spacer()
                            if todos.contains(where: { !$0.isCompleted }) {
                                Button(L10n.t("余项移明早 9:00", "Move Left to 9 AM", language: lang)) {
                                    withAnimation { _ = vm.postponeTodayRemainingTodos(hour: 9) }
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                                .help(L10n.t("将今日未完成待办统一移到明天上午 9:00", "Move remaining todos to tomorrow 09:00", language: lang))
                            }
                        }
                        ForEach(todos) { TodoDetailRow(item: $0) }
                    }
                    if events.isEmpty && todos.isEmpty && overdue.isEmpty {
                        EmptyState(icon: "sparkles", text: L10n.t("今天没有安排", "All clear for today", language: lang))
                    }
                }

                Spacer(minLength: 56)
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
        }
        .sheet(isPresented: $showAddEvent) {
            AddEventView(isPresented: $showAddEvent, initialDate: eventInitialDate).environmentObject(vm)
        }
        .sheet(isPresented: $showAddProjectTodo) {
            AddTodoView(
                isPresented: $showAddProjectTodo,
                initialTitle: vm.activeSuiteProjectName.map { "[\($0)] " } ?? ""
            )
            .environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showAddEvent = false
            showAddProjectTodo = false
        }
    }

    private func copyDailyReport() {
        let md = ReportExporter.dailyMarkdown(
            events: events,
            todos: todos,
            focusStats: focusTimer.todayStats,
            activitySnapshot: SuiteBridge.loadActivityLoggerSnapshot(),
            markWriteSnapshot: SuiteBridge.loadMarkWriteSnapshot(),
            language: lang
        )
        copyToPasteboard(md)
    }

    private func copyDailyPlainChatReport() {
        let text = ReportExporter.dailyPlainChatText(
            events: events,
            todos: todos,
            focusStats: focusTimer.todayStats,
            activitySnapshot: SuiteBridge.loadActivityLoggerSnapshot(),
            markWriteSnapshot: SuiteBridge.loadMarkWriteSnapshot()
        )
        copyToPasteboard(text)
    }

    private func copyFreeSlots(tone: FreeSlotFormatter.Tone) {
        let text = FreeSlotFormatter.formatAvailability(events: vm.visibleCalendarEvents, tone: tone)
        copyToPasteboard(text)
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        withAnimation { copiedReport = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation { copiedReport = false }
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
    var language: AppLanguage = .zh
    var copiedReport: Bool = false
    var onCopyReport: (() -> Void)? = nil
    var onCopyPlainChatReport: (() -> Void)? = nil
    var onCopyFreeSlotsPolite: (() -> Void)? = nil
    var onCopyFreeSlotsConcise: (() -> Void)? = nil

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
                Text(total == 0
                     ? L10n.t("今天清单为空", "No todos today", language: language)
                     : L10n.t("完成 \(done)/\(total)", "Done \(done)/\(total)", language: language))
                    .font(.system(size: 16, weight: .semibold))
                Text(L10n.t("\(events) 个日程 · \(overdue) 个逾期", "\(events) events · \(overdue) overdue", language: language))
                    .font(.system(size: 13))
                    .foregroundColor(overdue > 0 ? .red : .secondary)
                if focusStats.sessions > 0 {
                    Text(L10n.t("专注 \(focusStats.sessions) 次 · \(focusStats.totalMinutes) 分钟",
                                "Focus \(focusStats.sessions)x · \(focusStats.totalMinutes)m", language: language))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.orange)
                }
            }
            Spacer()
            if let onCopyReport {
                Menu {
                    if let onCopyPlainChatReport {
                        Button(L10n.t("复制群聊直贴日报（微信/飞书）", "Copy Plain Chat Report", language: language)) {
                            onCopyPlainChatReport()
                        }
                    }
                    Button(L10n.t("复制完整 Markdown 日报", "Copy Markdown Daily Report", language: language)) {
                        onCopyReport()
                    }
                    if let onCopyFreeSlotsPolite, let onCopyFreeSlotsConcise {
                        Divider()
                        Button(L10n.t("复制近期空档（礼貌约会）", "Copy Free Slots (Polite)", language: language)) {
                            onCopyFreeSlotsPolite()
                        }
                        Button(L10n.t("复制近期空档（简洁版）", "Copy Free Slots (Concise)", language: language)) {
                            onCopyFreeSlotsConcise()
                        }
                    }
                } label: {
                    Image(systemName: copiedReport ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(copiedReport ? .green : .secondary)
                        .frame(width: 30, height: 30)
                        .background(Color.primary.opacity(0.07), in: Circle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(L10n.t("一键复制群聊日报、完整 Markdown 日报或近 3 个工作日约会空档", "Copy daily report or next 3-day free slots", language: language))
            }
        }
        .padding(14)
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
        CachedFormatters.hhmm(date)
    }
}

struct SmartGapCard: View {
    let recommendation: GapRecommendation
    var language: AppLanguage = .zh
    let onSchedule: () -> Bool
    let onFocus: () -> Void
    @State private var scheduled = false

    private var gapRangeText: String {
        "\(CachedFormatters.hhmm(recommendation.gap.start))–\(CachedFormatters.hhmm(recommendation.gap.end))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.purple)
                Text(L10n.t(
                    "\(gapRangeText) 有 \(recommendation.gapMinutes) 分钟空档",
                    "\(gapRangeText) · \(recommendation.gapMinutes)m free gap",
                    language: language
                ))
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.purple)
                Spacer()
            }

            Text(L10n.t(
                "适合推进「\(recommendation.todo.title)」",
                "Great slot for \"\(recommendation.todo.title)\"",
                language: language
            ))
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)

            HStack(spacing: 8) {
                Button(action: {
                    if onSchedule() {
                        withAnimation { scheduled = true }
                    }
                }) {
                    Label(
                        scheduled ? L10n.t("已排程", "Scheduled", language: language) : L10n.t("排程 \(recommendation.suggestedMinutes)m", "Block \(recommendation.suggestedMinutes)m", language: language),
                        systemImage: scheduled ? "checkmark" : "calendar.badge.plus"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(scheduled ? .green : .purple)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background((scheduled ? Color.green : Color.purple).opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(scheduled)

                Button(action: onFocus) {
                    Label(L10n.t("立即专注", "Focus Now", language: language), systemImage: "timer")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color.purple.opacity(0.07), in: RoundedRectangle(cornerRadius: 15))
        .onChange(of: recommendation) { _, _ in
            scheduled = false
        }
    }
}
