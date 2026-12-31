import AppKit
import SwiftUI

enum AppTab: String, CaseIterable {
    case today = "今天"
    case upcoming = "接下来"
    case todos = "待办"

    var icon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .upcoming: return "calendar"
        case .todos: return "checklist"
        }
    }

    var next: AppTab {
        switch self {
        case .today: return .upcoming
        case .upcoming: return .todos
        case .todos: return .today
        }
    }

    var previous: AppTab {
        switch self {
        case .today: return .todos
        case .upcoming: return .today
        case .todos: return .upcoming
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var focusTimer: FocusTimerManager
    @State private var selectedTab: AppTab = .today
    @State private var showSettings = false
    @State private var showInsights = false
    @State private var showCommandPalette = false
    @State private var showQuickNewEvent = false
    @State private var horizontalScrollMonitor: Any?
    @State private var keyDownMonitor: Any?
    @State private var horizontalScrollAccumulator: CGFloat = 0
    @State private var horizontalScrollDirection: CGFloat = 0
    @State private var horizontalScrollResetWorkItem: DispatchWorkItem?
    @Namespace private var tabNS

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                HeaderBar(showSettings: $showSettings, showInsights: $showInsights)
                    .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)
                TabBar(selected: $selectedTab, ns: tabNS)
                    .padding(.horizontal, 18).padding(.bottom, 10)
                if focusTimer.isActive {
                    FocusTimerBanner()
                        .padding(.horizontal, 18)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Divider().opacity(0.12)
                Group {
                    switch selectedTab {
                    case .today:    TodayTab()
                    case .upcoming: UpcomingTab()
                    case .todos:    TodosTab()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.18), value: selectedTab)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(TapGesture().onEnded {
                NotificationCenter.default.post(name: .calendarTodoParentTapped, object: nil)
            })
            VoiceButton().padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .tint(Color(red: 0.875, green: 0.420, blue: 0.153))
        .preferredColorScheme(settings.appearanceMode.colorScheme)
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    moveTab(value.translation.width)
                }
        )
        .sheet(isPresented: $showSettings) {
            SettingsView(isPresented: $showSettings)
                .environmentObject(vm)
                .environmentObject(settings)
        }
        .sheet(isPresented: $showInsights) {
            InsightsView(isPresented: $showInsights)
                .environmentObject(vm)
                .environmentObject(settings)
                .environmentObject(focusTimer)
        }
        .sheet(isPresented: $showCommandPalette) {
            CommandPaletteView(isPresented: $showCommandPalette, actions: paletteActions) { actionID in
                executePaletteAction(actionID)
            }
            .environmentObject(settings)
        }
        .sheet(isPresented: $showQuickNewEvent) {
            AddEventView(isPresented: $showQuickNewEvent).environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoOpenSettings)) { _ in
            let hadOtherSheet = showInsights || showCommandPalette || showQuickNewEvent
            showInsights = false
            showCommandPalette = false
            showQuickNewEvent = false
            if hadOtherSheet {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    showSettings = true
                }
            } else {
                showSettings = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoOpenInsights)) { _ in
            let hadOtherSheet = showSettings || showCommandPalette || showQuickNewEvent
            showSettings = false
            showCommandPalette = false
            showQuickNewEvent = false
            if hadOtherSheet {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    showInsights = true
                }
            } else {
                showInsights = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoSelectTab)) { note in
            if let tab = note.object as? AppTab {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    selectedTab = tab
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showSettings = false
            showInsights = false
            showCommandPalette = false
            showQuickNewEvent = false
        }
        .onAppear {
            installHorizontalScrollMonitor()
            installKeyDownMonitor()
        }
        .onDisappear {
            removeHorizontalScrollMonitor()
            removeKeyDownMonitor()
        }
    }

    private func moveTab(_ direction: CGFloat) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            selectedTab = direction < 0 ? selectedTab.next : selectedTab.previous
        }
    }

    private func installKeyDownMonitor() {
        guard keyDownMonitor == nil else { return }
        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKeyDown(event) ? nil : event
        }
    }

    private func removeKeyDownMonitor() {
        if let keyDownMonitor {
            NSEvent.removeMonitor(keyDownMonitor)
            self.keyDownMonitor = nil
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if event.keyCode == 53 && flags.isEmpty { // Esc
            if showSettings {
                showSettings = false
                return true
            }
            if showInsights {
                showInsights = false
                return true
            }
            if showCommandPalette {
                showCommandPalette = false
                return true
            }
            if NSApp.keyWindow?.attachedSheet != nil {
                return false
            }
            NotificationCenter.default.post(name: .calendarTodoRequestHidePanel, object: nil)
            return true
        }

        guard !showSettings, !showInsights, !showCommandPalette, !showQuickNewEvent,
              NSApp.keyWindow?.attachedSheet == nil, NSApp.modalWindow == nil else {
            return false
        }

        guard flags == .command, let chars = event.charactersIgnoringModifiers?.lowercased() else {
            return false
        }

        switch chars {
        case "1":
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) { selectedTab = .today }
            return true
        case "2":
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) { selectedTab = .upcoming }
            return true
        case "3":
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) { selectedTab = .todos }
            return true
        case "4":
            showInsights = true
            return true
        case "k":
            showCommandPalette = true
            return true
        case "n":
            selectedTab = .todos
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .calendarTodoOpenNewTodo, object: nil)
            }
            return true
        case "f":
            selectedTab = .todos
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .calendarTodoFocusSearch, object: nil)
            }
            return true
        case "r":
            vm.refreshAll()
            return true
        case ",":
            showSettings = true
            return true
        default:
            return false
        }
    }

    private func installHorizontalScrollMonitor() {
        guard horizontalScrollMonitor == nil else { return }
        horizontalScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            handleHorizontalScroll(event) ? nil : event
        }
    }

    private func removeHorizontalScrollMonitor() {
        if let horizontalScrollMonitor {
            NSEvent.removeMonitor(horizontalScrollMonitor)
            self.horizontalScrollMonitor = nil
        }
        horizontalScrollResetWorkItem?.cancel()
        horizontalScrollResetWorkItem = nil
        horizontalScrollAccumulator = 0
        horizontalScrollDirection = 0
    }

    private func handleHorizontalScroll(_ event: NSEvent) -> Bool {
        guard !showSettings, !showInsights, !showCommandPalette, !showQuickNewEvent,
              NSApp.keyWindow?.attachedSheet == nil, NSApp.modalWindow == nil else {
            return false
        }
        guard event.momentumPhase.isEmpty else { return false }
        let horizontal = -event.scrollingDeltaX
        guard abs(horizontal) > 4, abs(horizontal) > abs(event.scrollingDeltaY) else { return false }

        let direction: CGFloat = horizontal < 0 ? -1 : 1
        if horizontalScrollDirection != 0, horizontalScrollDirection != direction {
            horizontalScrollAccumulator = 0
        }
        horizontalScrollDirection = direction
        horizontalScrollAccumulator += abs(horizontal)

        let threshold: CGFloat = 34
        if horizontalScrollAccumulator >= threshold {
            moveTab(direction)
            horizontalScrollAccumulator = 0
        }
        scheduleHorizontalScrollReset()
        return true
    }

    private func scheduleHorizontalScrollReset() {
        horizontalScrollResetWorkItem?.cancel()
        let work = DispatchWorkItem {
            horizontalScrollAccumulator = 0
            horizontalScrollDirection = 0
        }
        horizontalScrollResetWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    private var paletteActions: [PaletteAction] {
        let lang = settings.language
        return [
            PaletteAction(id: "new_todo", title: L10n.t("新建待办", "New Todo", language: lang), subtitle: L10n.t("支持自然语言时间解析", "Supports natural language dates", language: lang), icon: "plus.circle.fill", shortcut: "⌘N", keywords: ["todo", "add", "待办", "新建"]),
            PaletteAction(id: "clip_to_todo", title: L10n.t("剪贴板 / ClipStack 转待办", "Clipboard / ClipStack to Todo", language: lang), subtitle: L10n.t("读取最新剪贴内容并解析时间", "Import latest clip with NLP", language: lang), icon: "doc.on.clipboard", shortcut: "", keywords: ["clipstack", "clipboard", "paste", "剪贴板"]),
            PaletteAction(id: "new_event", title: L10n.t("新建系统日程", "New Calendar Event", language: lang), subtitle: L10n.t("写入 Apple 日历", "Save to Apple Calendar", language: lang), icon: "calendar.badge.plus", shortcut: "", keywords: ["event", "calendar", "日程", "会议"]),
            PaletteAction(id: "focus_next", title: L10n.t("开始专注下一个待办", "Focus Next Todo", language: lang), subtitle: L10n.t("启动 \(settings.defaultFocusMinutes) 分钟番茄钟", "Start \(settings.defaultFocusMinutes)m Pomodoro", language: lang), icon: "timer", shortcut: "", keywords: ["focus", "pomodoro", "专注", "番茄"]),
            PaletteAction(id: "postpone_overdue", title: L10n.t("顺延全部逾期待办到今天", "Move Overdue to Today", language: lang), subtitle: L10n.t("批量调整过期事项", "Reschedule all overdue todos", language: lang), icon: "arrow.uturn.forward", shortcut: "", keywords: ["overdue", "postpone", "逾期", "顺延"]),
            PaletteAction(id: "move_remaining_tomorrow", title: L10n.t("今日余项移至明早 9:00", "Move Today's Remaining to 9 AM", language: lang), subtitle: L10n.t("晚间一键收尾（支持撤销）", "Calm evening wrap-up with undo", language: lang), icon: "sunrise", shortcut: "", keywords: ["tomorrow", "wrap", "明早", "余项", "收尾"]),
            PaletteAction(id: "copy_free_slots", title: L10n.t("复制近 3 个工作日约会空档", "Copy Next 3-Day Free Slots", language: lang), subtitle: L10n.t("自动避开法定节假日，礼貌中文话术", "Skips holidays, polite Chinese copy", language: lang), icon: "calendar.badge.clock", shortcut: "", keywords: ["slot", "free", "meeting", "空档", "约会", "时间"]),
            PaletteAction(id: "copy_daily_chat", title: L10n.t("复制群聊直贴纯文本日报", "Copy Plain Chat Daily Report", language: lang), subtitle: L10n.t("无 Markdown 符号，直贴微信 / 飞书", "Clean plain text for chat", language: lang), icon: "text.bubble", shortcut: "", keywords: ["chat", "daily", "report", "群聊", "纯文本", "日报"]),
            PaletteAction(id: "copy_daily", title: L10n.t("复制今日 Markdown 日报", "Copy Daily Markdown Report", language: lang), subtitle: L10n.t("含已完成、待办与专注时长", "Completed, pending & focus", language: lang), icon: "doc.on.doc", shortcut: "", keywords: ["report", "daily", "markdown", "日报"]),
            PaletteAction(id: "copy_weekly", title: L10n.t("复制 7 天 Markdown 周报", "Copy Weekly Markdown Report", language: lang), subtitle: L10n.t("近 7 天会议与专注统计", "7-day meetings & focus summary", language: lang), icon: "doc.text", shortcut: "", keywords: ["weekly", "report", "周报"]),
            PaletteAction(id: "export_markwrite", title: L10n.t("导出周报到 MarkWrite 目录", "Export Weekly Report to MarkWrite", language: lang), subtitle: settings.markWriteExportFolder, icon: "square.and.arrow.up", shortcut: "", keywords: ["markwrite", "export", "markdown", "导出"]),
            PaletteAction(id: "open_insights", title: L10n.t("打开 7 天时间洞察", "Open 7-Day Time Insights", language: lang), subtitle: L10n.t("会议 vs 专注柱状图", "Meetings vs Focus chart", language: lang), icon: "chart.bar.fill", shortcut: "⌘4", keywords: ["insights", "stats", "洞察", "统计"]),
            PaletteAction(id: "toggle_pin", title: settings.isPinned ? L10n.t("取消钉住侧边栏", "Unpin Sidebar", language: lang) : L10n.t("钉住侧边栏", "Pin Sidebar", language: lang), subtitle: L10n.t("移开鼠标不自动收起", "Keep panel open on hover out", language: lang), icon: "pin.fill", shortcut: "", keywords: ["pin", "钉住", "固定"]),
            PaletteAction(id: "sync_now", title: L10n.t("立即同步日历与提醒事项", "Sync Calendar & Reminders", language: lang), subtitle: "", icon: "arrow.clockwise", shortcut: "⌘R", keywords: ["sync", "refresh", "同步", "刷新"]),
            PaletteAction(id: "open_settings", title: L10n.t("打开偏好设置", "Open Preferences", language: lang), subtitle: "", icon: "gearshape.fill", shortcut: "⌘,", keywords: ["settings", "preferences", "设置"])
        ]
    }

    private func executePaletteAction(_ id: String) {
        switch id {
        case "new_todo":
            selectedTab = .todos
            DispatchQueue.main.async { NotificationCenter.default.post(name: .calendarTodoOpenNewTodo, object: nil) }
        case "clip_to_todo":
            if let raw = SuiteBridge.loadLatestClipText(),
               let structured = MeetingNotesChecklistImporter.parse(raw) {
                let parsed = NaturalLanguageTodoParser.parse(structured.title)
                vm.addTodo(
                    title: parsed.title,
                    notes: structured.notes,
                    date: parsed.date ?? Date(),
                    priority: parsed.priority ?? .none,
                    recurrence: parsed.recurrence ?? .none
                )
                selectedTab = .todos
            }
        case "export_markwrite":
            let insights = TimeInsightsAnalyzer.weeklySummary(events: vm.visibleCalendarEvents, todos: vm.todos, focusDailyStats: focusTimer.dailyStats, language: settings.language)
            let md = ReportExporter.weeklyMarkdown(
                insights: insights,
                activitySnapshot: SuiteBridge.loadActivityLoggerSnapshot(),
                markWriteSnapshot: SuiteBridge.loadMarkWriteSnapshot(),
                language: settings.language
            )
            if let savedURL = try? SuiteBridge.exportMarkdown(content: md, fileName: "CalendarTodo-周报-\(CachedFormatters.dayKey(Date())).md", toFolder: settings.markWriteExportFolder) {
                SuiteBridge.openInMarkWrite(savedURL)
            }
        case "new_event":
            showQuickNewEvent = true
        case "focus_next":
            if let next = vm.todosToday().first(where: { !$0.isCompleted }) ?? vm.todosPending().first {
                withAnimation { focusTimer.start(todo: next, durationMinutes: settings.defaultFocusMinutes) }
            }
        case "postpone_overdue":
            withAnimation { _ = vm.postponeOverdueTodos(dayOffset: 0, hour: 18) }
        case "move_remaining_tomorrow":
            withAnimation { _ = vm.postponeTodayRemainingTodos(hour: 9) }
        case "copy_free_slots":
            let text = FreeSlotFormatter.formatAvailability(events: vm.visibleCalendarEvents, tone: .polite)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        case "copy_daily_chat":
            let text = ReportExporter.dailyPlainChatText(
                events: vm.eventsToday(),
                todos: vm.todosToday(),
                focusStats: focusTimer.todayStats,
                activitySnapshot: SuiteBridge.loadActivityLoggerSnapshot(),
                markWriteSnapshot: SuiteBridge.loadMarkWriteSnapshot()
            )
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        case "copy_daily":
            let md = ReportExporter.dailyMarkdown(
                events: vm.eventsToday(),
                todos: vm.todosToday(),
                focusStats: focusTimer.todayStats,
                activitySnapshot: SuiteBridge.loadActivityLoggerSnapshot(),
                markWriteSnapshot: SuiteBridge.loadMarkWriteSnapshot(),
                language: settings.language
            )
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(md, forType: .string)
        case "copy_weekly":
            let insights = TimeInsightsAnalyzer.weeklySummary(events: vm.visibleCalendarEvents, todos: vm.todos, focusDailyStats: focusTimer.dailyStats, language: settings.language)
            let md = ReportExporter.weeklyMarkdown(insights: insights, language: settings.language)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(md, forType: .string)
        case "open_insights":
            showInsights = true
        case "toggle_pin":
            withAnimation { settings.isPinned.toggle() }
        case "sync_now":
            vm.refreshAll()
        case "open_settings":
            showSettings = true
        default:
            break
        }
    }
}

struct HeaderBar: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @Binding var showSettings: Bool
    @Binding var showInsights: Bool

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return L10n.greeting(hour: h, language: settings.language)
    }

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Text(greeting).font(.system(size: 22, weight: .bold)).lineLimit(1)
                Text(vm.dayTick, format: .dateTime.locale(settings.language.locale).month().day().weekday())
                    .font(.system(size: 13, weight: .medium)).foregroundColor(.secondary).lineLimit(1)
                CalendarStatusLine()
            }
            .frame(minWidth: 0, alignment: .leading)
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                Button(action: { showInsights = true }) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color.primary.opacity(0.07))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .help("时间洞察 (⌘4)")

                Button(action: { withAnimation(.spring(response: 0.25)) { settings.isPinned.toggle() } }) {
                    Image(systemName: settings.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(settings.isPinned ? .accentColor : .secondary)
                        .frame(width: 30, height: 30)
                        .background(settings.isPinned ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.07))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .help(settings.isPinned ? "已钉住侧边栏（点击取消）" : "钉住侧边栏，移开鼠标不自动收起")

                Button(action: { vm.refreshAll() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color.primary.opacity(0.07)).clipShape(Circle())
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .help("刷新日历与待办 (⌘R)")

                Button(action: { withAnimation { settings.appearanceMode = settings.appearanceMode.next } }) {
                    Image(systemName: settings.appearanceMode.icon)
                        .font(.system(size: 11)).foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color.primary.opacity(0.07)).clipShape(Circle())
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .help("外观：\(settings.appearanceMode.label)")

                Button(action: { showSettings = true }) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 11)).foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color.primary.opacity(0.07)).clipShape(Circle())
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .help("偏好设置 (⌘,)")
            }
        }
    }
}

struct CalendarStatusLine: View {
    @EnvironmentObject var vm: AppViewModel

    private var text: String {
        if vm.remindersAccess.needsAttention {
            return vm.remindersAccess.message(subject: "提醒事项")
        }
        if let last = vm.lastCalendarRefresh {
            return "日历/待办 \(CachedFormatters.hhmm(last)) 更新"
        }
        return vm.calendarAccess.message
    }

    private var color: Color {
        let state = vm.remindersAccess.needsAttention ? vm.remindersAccess : vm.calendarAccess
        switch state {
        case .denied, .failed: return .red
        case .requesting: return .orange
        default: return .secondary
        }
    }

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(color.opacity(0.85))
            .lineLimit(1)
            .truncationMode(.tail)
            .minimumScaleFactor(0.85)
    }
}

struct TabBar: View {
    @EnvironmentObject var settings: AppSettings
    @Binding var selected: AppTab
    let ns: Namespace.ID

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { selected = tab } }) {
                    HStack(spacing: 6) {
                        Image(systemName: tab.icon).font(.system(size: 12, weight: .medium))
                        Text(L10n.tabTitle(tab, language: settings.language))
                            .font(.system(size: 13, weight: selected == tab ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(selected == tab ? .accentColor : .secondary)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background {
                        if selected == tab {
                            Capsule().fill(Color.accentColor.opacity(0.13))
                                .matchedGeometryEffect(id: "pill", in: ns)
                        }
                    }
                }
                .buttonStyle(.plain).frame(maxWidth: .infinity).contentShape(Capsule())
            }
        }
        .padding(4)
        .background(Color.primary.opacity(0.05), in: Capsule())
    }
}

struct FocusTimerBanner: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var focusTimer: FocusTimerManager

    private var accent: Color {
        if focusTimer.didCompleteSession { return .green }
        return focusTimer.phase == .shortBreak ? .teal : .orange
    }

    var body: some View {
        if focusTimer.isActive {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: focusTimer.didCompleteSession ? "checkmark.seal.fill" : (focusTimer.phase == .shortBreak ? "cup.and.saucer.fill" : "timer"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(accent)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(focusTimer.phase == .shortBreak ? "5 分钟短休" : (focusTimer.activeTodo?.title ?? "专注中"))
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        Text(focusTimer.didCompleteSession
                             ? (focusTimer.phase == .shortBreak ? "休息结束！" : "专注完成！")
                             : (focusTimer.isRunning ? focusTimer.phase.label : "已暂停"))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    FocusTimerCountdownText(tickState: focusTimer.tickState, accent: accent)

                    if focusTimer.didCompleteSession && focusTimer.phase == .focus {
                        Button("休5分") {
                            withAnimation { focusTimer.startShortBreak(minutes: 5) }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.teal)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.teal.opacity(0.14), in: Capsule())
                    } else if !focusTimer.didCompleteSession {
                        Button(action: { focusTimer.toggleAmbientNoise() }) {
                            Image(systemName: focusTimer.isAmbientNoiseEnabled ? "cloud.rain.fill" : "cloud.rain")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(focusTimer.isAmbientNoiseEnabled ? .blue : .secondary)
                                .frame(width: 24, height: 24)
                                .background(
                                    (focusTimer.isAmbientNoiseEnabled ? Color.blue.opacity(0.16) : Color.primary.opacity(0.08)),
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                        .help(focusTimer.isAmbientNoiseEnabled ? "关闭专注白噪音" : "开启专注雨声白噪音")

                        Button(action: { focusTimer.togglePause() }) {
                            Image(systemName: focusTimer.isRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.primary)
                                .frame(width: 24, height: 24)
                                .background(Color.primary.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    if let todo = focusTimer.activeTodo, focusTimer.phase == .focus {
                        Button(action: {
                            if !todo.isCompleted {
                                vm.toggleComplete(todo)
                            }
                            withAnimation { focusTimer.stop() }
                        }) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .background(Color.green, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .help("完成该待办并结束专注")
                    }

                    Button(action: { withAnimation { focusTimer.stop() } }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Color.primary.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("停止计时")
                }

                FocusTimerProgressBar(
                    tickState: focusTimer.tickState,
                    totalSeconds: focusTimer.totalSeconds,
                    accent: accent
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        }
    }
}

private struct FocusTimerCountdownText: View {
    @ObservedObject var tickState: FocusTimerManager.TickState
    let accent: Color

    var body: some View {
        let minutes = tickState.remainingSeconds / 60
        let seconds = tickState.remainingSeconds % 60
        Text(String(format: "%02d:%02d", minutes, seconds))
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundColor(accent)
    }
}

private struct FocusTimerProgressBar: View {
    @ObservedObject var tickState: FocusTimerManager.TickState
    let totalSeconds: Int
    let accent: Color

    var body: some View {
        let progress = totalSeconds > 0
            ? min(max(Double(totalSeconds - tickState.remainingSeconds) / Double(totalSeconds), 0), 1)
            : 0
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(accent)
                    .frame(width: geo.size.width * progress)
                    .animation(.linear(duration: 0.4), value: progress)
            }
        }
        .frame(height: 3)
    }
}
