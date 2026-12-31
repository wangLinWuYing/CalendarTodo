import SwiftUI
import XCTest
@testable import CalendarTodo

final class CalendarTodoTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var vm: AppViewModel!

    override func setUp() {
        super.setUp()
        suiteName = "com.local.CalendarTodoTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        vm = AppViewModel(userDefaults: defaults, autoSync: false)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        vm = nil
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testAddUpdateToggleDeleteTodoAndPersistence() {
        let now = Date()
        vm.addTodo(title: "整理周报", notes: "总结本周进展", date: now, priority: .medium)
        XCTAssertEqual(vm.todos.count, 1)
        let added = vm.todos[0]
        XCTAssertEqual(added.title, "整理周报")
        XCTAssertEqual(added.priority, .medium)
        XCTAssertFalse(added.isCompleted)

        vm.updateTodo(added, title: "整理季度报告", notes: "补充指标", date: now, priority: .high)
        XCTAssertEqual(vm.todos[0].title, "整理季度报告")
        XCTAssertEqual(vm.todos[0].priority, .high)

        vm.toggleComplete(vm.todos[0])
        XCTAssertTrue(vm.todos[0].isCompleted)

        // Verify persistence into isolated UserDefaults
        let reloaded = AppViewModel(userDefaults: defaults, autoSync: false)
        XCTAssertEqual(reloaded.todos.count, 1)
        XCTAssertEqual(reloaded.todos[0].title, "整理季度报告")
        XCTAssertTrue(reloaded.todos[0].isCompleted)

        vm.delete(vm.todos[0])
        XCTAssertTrue(vm.todos.isEmpty)
    }

    func testTodoDateBucketsAndSorting() {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let yesterday = cal.date(byAdding: .day, value: -1, to: todayStart)!
        let todayNoon = cal.date(byAdding: .hour, value: 12, to: todayStart)!
        let tomorrow = cal.date(byAdding: .day, value: 1, to: todayNoon)!
        let daySevenLate = cal.date(byAdding: .hour, value: 23, to: cal.date(byAdding: .day, value: 7, to: todayStart)!)!
        let dayEight = cal.date(byAdding: .day, value: 8, to: todayNoon)!

        vm.addTodo(title: "逾期待办", date: yesterday, priority: .low)
        vm.addTodo(title: "今日低优", date: todayNoon, priority: .low)
        vm.addTodo(title: "今日高优", date: todayNoon, priority: .high)
        vm.addTodo(title: "明日待办", date: tomorrow, priority: .none)
        vm.addTodo(title: "第7天晚间待办", date: daySevenLate, priority: .none)
        vm.addTodo(title: "第8天待办", date: dayEight, priority: .none)

        XCTAssertEqual(vm.todosOverdue().map(\.title), ["逾期待办"])
        XCTAssertEqual(vm.todosToday().map(\.title), ["今日高优", "今日低优"])
        XCTAssertEqual(vm.todosUpcoming(days: 7).map(\.title), ["明日待办", "第7天晚间待办"])
    }

    func testEventsTodayIncludesEarlierAndMultiDayEvents() {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let earlierStart = cal.date(byAdding: .minute, value: 1, to: todayStart)!
        let earlierEnd = cal.date(byAdding: .minute, value: 30, to: todayStart)!
        let yesterdayStart = cal.date(byAdding: .day, value: -1, to: todayStart)!
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!
        let tomorrowNoon = cal.date(byAdding: .hour, value: 12, to: tomorrowStart)!
        let dayEight = cal.date(byAdding: .day, value: 8, to: todayStart)!

        vm.calendarEvents = [
            CalendarEvent(id: "1", title: "今日凌晨已结束日程", startDate: earlierStart, endDate: earlierEnd, isAllDay: false, calendar: "工作", color: nil),
            CalendarEvent(id: "2", title: "跨天进行中日程", startDate: yesterdayStart, endDate: tomorrowStart, isAllDay: true, calendar: "个人", color: nil),
            CalendarEvent(id: "3", title: "明日会议", startDate: tomorrowNoon, endDate: cal.date(byAdding: .hour, value: 1, to: tomorrowNoon)!, isAllDay: false, calendar: "工作", color: nil),
            CalendarEvent(id: "4", title: "下周之后日程", startDate: dayEight, endDate: cal.date(byAdding: .hour, value: 1, to: dayEight)!, isAllDay: false, calendar: "工作", color: nil),
        ]

        XCTAssertEqual(vm.eventsToday().map(\.id), ["1", "2"])
        XCTAssertEqual(vm.eventsUpcoming().map(\.id), ["3"])
    }

    func testAppTabCycling() {
        XCTAssertEqual(AppTab.allCases, [.today, .upcoming, .todos])
        XCTAssertEqual(AppTab.today.next, .upcoming)
        XCTAssertEqual(AppTab.upcoming.next, .todos)
        XCTAssertEqual(AppTab.todos.next, .today)
        XCTAssertEqual(AppTab.today.previous, .todos)
        XCTAssertEqual(AppTab.upcoming.previous, .today)
        XCTAssertEqual(AppTab.todos.previous, .upcoming)
    }

    func testCalendarAccessStateMessages() {
        XCTAssertTrue(CalendarAccessState.unknown.needsAttention)
        XCTAssertTrue(CalendarAccessState.denied.needsAttention)
        XCTAssertTrue(CalendarAccessState.failed("err").needsAttention)
        XCTAssertFalse(CalendarAccessState.requesting.needsAttention)
        XCTAssertFalse(CalendarAccessState.granted.needsAttention)
        XCTAssertEqual(CalendarAccessState.denied.message(subject: "提醒事项"), "未获得提醒事项权限")
    }

    func testAppSettingsPersistenceAndAppearanceCycle() {
        let s1 = AppSettings(userDefaults: defaults, syncLoginItem: false)
        XCTAssertEqual(s1.appearanceMode, .system)
        XCTAssertEqual(s1.panelEdge, .right)
        XCTAssertTrue(s1.edgeTriggerEnabled)
        XCTAssertTrue(s1.pauseEdgeInFullscreen)
        XCTAssertEqual(s1.hotKeyPreset, .optionSpace)
        XCTAssertEqual(s1.menuBarDisplayMode, .nextEvent)

        s1.appearanceMode = s1.appearanceMode.next
        XCTAssertEqual(s1.appearanceMode, .light)
        s1.appearanceMode = s1.appearanceMode.next
        XCTAssertEqual(s1.appearanceMode, .dark)
        s1.panelEdge = .left
        s1.edgeHoverDelayMs = 150
        s1.pauseEdgeInFullscreen = false
        s1.hotKeyPreset = .commandShiftC
        s1.menuBarDisplayMode = .todoCount

        let s2 = AppSettings(userDefaults: defaults, syncLoginItem: false)
        XCTAssertEqual(s2.appearanceMode, .dark)
        XCTAssertEqual(s2.panelEdge, .left)
        XCTAssertEqual(s2.edgeHoverDelayMs, 150)
        XCTAssertFalse(s2.pauseEdgeInFullscreen)
        XCTAssertEqual(s2.hotKeyPreset, .commandShiftC)
        XCTAssertEqual(s2.menuBarDisplayMode, .todoCount)
        XCTAssertNotNil(HotKeyPreset.optionSpace.carbonSpec)
        XCTAssertNil(HotKeyPreset.disabled.carbonSpec)
    }

    func testMenuBarSummaryFormatter() {
        let cal = Calendar.current
        let base = cal.date(bySettingHour: 10, minute: 0, second: 0, of: Date())!
        let allDay = CalendarEvent(id: "a", title: "全天纪念日", startDate: cal.startOfDay(for: base), endDate: cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: base))!, isAllDay: true, calendar: "个人", color: nil)
        let soon = CalendarEvent(id: "b", title: "产品周会讨论", startDate: base.addingTimeInterval(15 * 60), endDate: base.addingTimeInterval(45 * 60), isAllDay: false, calendar: "工作", color: nil)
        let ongoing = CalendarEvent(id: "c", title: "站会", startDate: base.addingTimeInterval(-5 * 60), endDate: base.addingTimeInterval(25 * 60), isAllDay: false, calendar: "工作", color: nil)
        let todos = [
            TodoItem(title: "未完成1", date: base, isCompleted: false),
            TodoItem(title: "已完成", date: base, isCompleted: true),
            TodoItem(title: "未完成2", date: base, isCompleted: false)
        ]

        XCTAssertEqual(MenuBarSummaryFormatter.title(mode: .iconOnly, events: [soon], todos: todos, now: base), "")
        XCTAssertEqual(MenuBarSummaryFormatter.title(mode: .todoCount, events: [soon], todos: todos, now: base), " 2")
        XCTAssertEqual(MenuBarSummaryFormatter.title(mode: .nextEvent, events: [allDay, soon], todos: todos, now: base), " 15m 产品周会讨论")
        XCTAssertEqual(MenuBarSummaryFormatter.title(mode: .nextEvent, events: [ongoing, soon], todos: todos, now: base), " 进行中 站会")
    }

    func testNaturalLanguageTodoParser() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        // 2026-12-25 10:00 (Friday)
        let ref = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 0))!

        let d1 = NaturalLanguageTodoParser.parse("明天下午3点半 发周报 !高", referenceDate: ref, calendar: cal)
        XCTAssertEqual(d1.title, "发周报")
        XCTAssertEqual(d1.priority, .high)
        let c1 = cal.dateComponents([.year, .month, .day, .hour, .minute], from: d1.date!)
        XCTAssertEqual(c1.day, 26)
        XCTAssertEqual(c1.hour, 15)
        XCTAssertEqual(c1.minute, 30)

        let d2 = NaturalLanguageTodoParser.parse("下周一 14:45 评审设计 !中", referenceDate: ref, calendar: cal)
        XCTAssertEqual(d2.title, "评审设计")
        XCTAssertEqual(d2.priority, .medium)
        let c2 = cal.dateComponents([.year, .month, .day, .hour, .minute], from: d2.date!)
        XCTAssertEqual(c2.day, 28)
        XCTAssertEqual(c2.hour, 14)
        XCTAssertEqual(c2.minute, 45)

        let d3 = NaturalLanguageTodoParser.parse("买牛奶", referenceDate: ref, calendar: cal)
        XCTAssertEqual(d3.title, "买牛奶")
        XCTAssertNil(d3.date)
        XCTAssertNil(d3.priority)
    }

    func testMeetingLinkExtractor() {
        let tencent = CalendarEvent(
            id: "1", title: "周会", startDate: Date(), endDate: Date().addingTimeInterval(3600),
            isAllDay: false, calendar: "工作", notes: "请准时参加 https://meeting.tencent.com/dm/abc123"
        )
        let link1 = MeetingLinkExtractor.extract(from: tencent)
        XCTAssertEqual(link1?.provider, "腾讯会议")
        XCTAssertEqual(link1?.url.absoluteString, "https://meeting.tencent.com/dm/abc123")

        let zoom = CalendarEvent(
            id: "2", title: "Sync", startDate: Date(), endDate: Date().addingTimeInterval(3600),
            isAllDay: false, calendar: "Work", url: URL(string: "https://us02web.zoom.us/j/123456789")
        )
        XCTAssertEqual(MeetingLinkExtractor.extract(from: zoom)?.provider, "Zoom")

        let plain = CalendarEvent(
            id: "3", title: "Docs", startDate: Date(), endDate: Date().addingTimeInterval(3600),
            isAllDay: false, calendar: "Work", notes: "See https://example.com/doc"
        )
        XCTAssertNil(MeetingLinkExtractor.extract(from: plain))
    }

    func testHiddenCalendarFiltering() {
        let appSettings = AppSettings(userDefaults: defaults, syncLoginItem: false)
        let filteredVM = AppViewModel(userDefaults: defaults, autoSync: false, settings: appSettings)
        let now = Date()
        filteredVM.calendarEvents = [
            CalendarEvent(id: "e1", title: "工作会议", startDate: now, endDate: now.addingTimeInterval(1800), isAllDay: false, calendar: "工作", calendarIdentifier: "cal-work"),
            CalendarEvent(id: "e2", title: "节假日", startDate: now, endDate: now.addingTimeInterval(1800), isAllDay: true, calendar: "节假日", calendarIdentifier: "cal-holiday")
        ]
        XCTAssertEqual(filteredVM.eventsToday().count, 2)

        appSettings.toggleCalendarVisibility("cal-holiday")
        XCTAssertEqual(filteredVM.eventsToday().map(\.id), ["e1"])
    }

    func testFocusTimerLifecycle() {
        let timer = FocusTimerManager(userDefaults: defaults, enableSystemAlerts: false)
        let todo = TodoItem(title: "写架构文档", date: Date())

        timer.start(todo: todo, durationMinutes: 1)
        XCTAssertTrue(timer.isActive)
        XCTAssertTrue(timer.isRunning)
        XCTAssertEqual(timer.formattedRemaining, "01:00")
        XCTAssertEqual(timer.menuBarTitle, " 01:00 写架构文档")

        timer.tick()
        XCTAssertEqual(timer.formattedRemaining, "00:59")

        timer.togglePause()
        XCTAssertFalse(timer.isRunning)
        timer.tick()
        XCTAssertEqual(timer.formattedRemaining, "00:59")

        timer.togglePause()
        for _ in 0..<59 {
            timer.tick()
        }
        XCTAssertTrue(timer.didCompleteSession)
        XCTAssertFalse(timer.isRunning)
        XCTAssertEqual(timer.menuBarTitle, " ✓ 写架构文档")
        XCTAssertEqual(timer.todayStats.sessions, 1)
        XCTAssertEqual(timer.todayStats.totalMinutes, 1)

        timer.startShortBreak(minutes: 5)
        XCTAssertEqual(timer.phase, .shortBreak)
        XCTAssertEqual(timer.menuBarTitle, " ☕ 05:00")

        timer.stop()
        XCTAssertFalse(timer.isActive)
        XCTAssertNil(timer.menuBarTitle)
    }

    func testTimeBlockPlannerSkipsBusyEvents() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        // Reference time: 10:07 -> rounds up to 10:15
        let ref = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 7))!
        let busyStart = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 30))!
        let busyEnd = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 11, minute: 20))!
        let busy = CalendarEvent(id: "b1", title: "周会", startDate: busyStart, endDate: busyEnd, isAllDay: false, calendar: "工作")

        // 30m slot starting 10:15 would collide with 10:30-11:20, so it shifts to 11:30-12:00
        let slot = TimeBlockPlanner.nextAvailableSlot(after: ref, durationMinutes: 30, busyEvents: [busy], calendar: cal)
        let startComps = cal.dateComponents([.hour, .minute], from: slot.start)
        let endComps = cal.dateComponents([.hour, .minute], from: slot.end)
        XCTAssertEqual(startComps.hour, 11)
        XCTAssertEqual(startComps.minute, 30)
        XCTAssertEqual(endComps.hour, 12)
        XCTAssertEqual(endComps.minute, 0)
    }

    func testWidgetSnapshotRoundTrip() {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("widget-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmp) }

        vm.addTodo(title: "检查发布产物", date: Date(), priority: .high)
        let snapshot = vm.buildWidgetSnapshot()
        snapshot.save(to: tmp)

        let loaded = CalendarTodoWidgetSnapshot.load(from: tmp)
        XCTAssertEqual(loaded?.totalToday, 1)
        XCTAssertEqual(loaded?.todos.first?.title, "检查发布产物")
    }

    func testURLCommandRouter() {
        let id = UUID()
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://today")!), .openTab(.today))
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://upcoming")!), .openTab(.upcoming))
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://settings")!), .openSettings)
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://add?title=Buy%20Milk")!), .addTodo(rawText: "Buy Milk"))
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://toggle?id=\(id.uuidString)")!), .toggleTodo(id: id))
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://focus?id=\(id.uuidString)&minutes=45")!), .startFocus(id: id, minutes: 45))
        XCTAssertNil(URLCommand.parse(URL(string: "https://example.com")!))
    }

    func testMeetingAlertEvaluator() {
        let now = Date()
        let imminent = CalendarEvent(id: "m1", title: "站会", startDate: now.addingTimeInterval(90), endDate: now.addingTimeInterval(1890), isAllDay: false, calendar: "工作")
        let later = CalendarEvent(id: "m2", title: "下午茶", startDate: now.addingTimeInterval(3600), endDate: now.addingTimeInterval(7200), isAllDay: false, calendar: "工作")
        let allDay = CalendarEvent(id: "m3", title: "假期", startDate: now, endDate: now.addingTimeInterval(86400), isAllDay: true, calendar: "个人")

        XCTAssertEqual(MeetingAlertEvaluator.nextImminentEvent(events: [allDay, later, imminent], now: now, leadMinutes: 2)?.id, "m1")
        XCTAssertNil(MeetingAlertEvaluator.nextImminentEvent(events: [imminent], now: now, leadMinutes: 2, alertedIDs: ["m1"]))
    }

    func testNaturalLanguageEventParser() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let ref = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 0))!

        let parsed = NaturalLanguageEventParser.parse("明天 14:00-15:30 设计评审 @3楼会议室", referenceDate: ref, calendar: cal)
        XCTAssertEqual(parsed.title, "设计评审")
        XCTAssertEqual(parsed.location, "3楼会议室")
        let s = cal.dateComponents([.day, .hour, .minute], from: parsed.startDate)
        let e = cal.dateComponents([.day, .hour, .minute], from: parsed.endDate)
        XCTAssertEqual(s.day, 26)
        XCTAssertEqual(s.hour, 14)
        XCTAssertEqual(e.hour, 15)
        XCTAssertEqual(e.minute, 30)
    }

    func testPostponeOverdueTodosAndReportExporter() {
        let cal = Calendar.current
        let yesterday = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: Date()))!
        vm.addTodo(title: "昨日未完成", date: yesterday, priority: .high, recurrence: .weekly)
        XCTAssertEqual(vm.todosOverdue().count, 1)

        let moved = vm.postponeOverdueTodos(dayOffset: 0, hour: 18)
        XCTAssertEqual(moved, 1)
        XCTAssertTrue(vm.todosOverdue().isEmpty)
        XCTAssertEqual(vm.todosToday().first?.recurrence, .weekly)

        let zhReport = ReportExporter.dailyMarkdown(
            events: [],
            todos: vm.todosToday(),
            focusStats: FocusDayStats(sessions: 2, totalMinutes: 50),
            language: .zh
        )
        XCTAssertTrue(zhReport.contains("# 日报总结"))
        XCTAssertTrue(zhReport.contains("昨日未完成"))
        XCTAssertTrue(zhReport.contains("共 50 分钟"))

        let enReport = ReportExporter.dailyMarkdown(
            events: [],
            todos: vm.todosToday(),
            focusStats: FocusDayStats(sessions: 1, totalMinutes: 25),
            language: .en
        )
        XCTAssertTrue(enReport.contains("# Daily Summary"))
        XCTAssertEqual(L10n.tabTitle(.today, language: .en), "Today")
        XCTAssertEqual(L10n.tabTitle(.today, language: .zh), "今天")
    }

    func testTimeInsightsAndUpdateChecker() {
        let cal = Calendar.current
        let today = cal.date(bySettingHour: 10, minute: 0, second: 0, of: Date())!
        let e1 = CalendarEvent(id: "i1", title: "周会", startDate: today, endDate: today.addingTimeInterval(3600), isAllDay: false, calendar: "工作")
        let t1 = TodoItem(title: "交付 v2.0", date: today, isCompleted: true)
        let t2 = TodoItem(title: "写文档", date: today, isCompleted: false)
        let key = FocusTimerManager.dayKey(for: today)

        let weekly = TimeInsightsAnalyzer.weeklySummary(
            events: [e1],
            todos: [t1, t2],
            focusDailyStats: [key: FocusDayStats(sessions: 3, totalMinutes: 75)],
            referenceDate: today,
            calendar: cal,
            language: .zh
        )
        XCTAssertEqual(weekly.days.count, 7)
        XCTAssertEqual(weekly.totalMeetingMinutes, 60)
        XCTAssertEqual(weekly.totalFocusMinutes, 75)
        XCTAssertEqual(weekly.totalCompletedTodos, 1)
        XCTAssertEqual(weekly.totalTodos, 2)
        XCTAssertEqual(weekly.completionRate, 0.5, accuracy: 0.001)

        let md = ReportExporter.weeklyMarkdown(insights: weekly, language: .zh)
        XCTAssertTrue(md.contains("近 7 天时间与待办周报"))
        XCTAssertTrue(md.contains("75 分钟"))

        XCTAssertTrue(UpdateChecker.isVersion("2.1.0", newerThan: "2.0.0"))
        XCTAssertTrue(UpdateChecker.isVersion("v2.0.1", newerThan: "2.0.0"))
        XCTAssertFalse(UpdateChecker.isVersion("2.0.0", newerThan: "2.0.0"))
        XCTAssertFalse(UpdateChecker.isVersion("1.9.9", newerThan: "2.0.0"))
        XCTAssertEqual(URLCommand.parse(URL(string: "calendartodo://insights")!), .openInsights)
    }

    func testCommandPaletteCustomMeetingDomainsAndEventReschedule() {
        let actions = [
            PaletteAction(id: "a", title: "复制今日 Markdown 日报", subtitle: "", icon: "doc", shortcut: "", keywords: ["daily", "report"]),
            PaletteAction(id: "b", title: "打开偏好设置", subtitle: "", icon: "gear", shortcut: "", keywords: ["settings"])
        ]
        XCTAssertEqual(CommandPaletteMatcher.filter(actions, query: "daily").map(\.id), ["a"])
        XCTAssertEqual(CommandPaletteMatcher.filter(actions, query: "设置").map(\.id), ["b"])
        XCTAssertEqual(CommandPaletteMatcher.filter(actions, query: "").count, 2)

        let corpEvent = CalendarEvent(
            id: "corp-1", title: "内部对齐", startDate: Date().addingTimeInterval(60), endDate: Date().addingTimeInterval(1860),
            isAllDay: false, calendar: "工作", notes: "Join https://meet.mycorp.internal/room/42"
        )
        XCTAssertNil(MeetingLinkExtractor.extract(from: corpEvent))
        XCTAssertEqual(MeetingLinkExtractor.extract(from: corpEvent, customDomains: ["meet.mycorp.internal"])?.provider, "meet.mycorp.internal")
        XCTAssertNotNil(MeetingAlertEvaluator.nextImminentEvent(events: [corpEvent], leadMinutes: 2, onlyWithMeetingLink: true, customDomains: ["meet.mycorp.internal"]))

        vm.calendarEvents = [corpEvent]
        let shifted = corpEvent.startDate.addingTimeInterval(1800)
        XCTAssertTrue(vm.rescheduleCalendarEvent(id: "corp-1", newStart: shifted))
        XCTAssertEqual(vm.calendarEvents.first?.startDate.timeIntervalSince1970 ?? 0, shifted.timeIntervalSince1970, accuracy: 1)
        XCTAssertTrue(vm.deleteCalendarEvent(id: "corp-1"))
        XCTAssertTrue(vm.calendarEvents.isEmpty)
    }

    func testNoteChecklistBilingualNLPAndWorldClock() {
        let notes = "说明行\n- [ ] 准备演示文稿\n- [x] 核对数据"
        let items = NoteChecklistParser.parse(notes)
        XCTAssertEqual(items.count, 2)
        XCTAssertFalse(items[0].isChecked)
        XCTAssertTrue(items[1].isChecked)
        XCTAssertEqual(NoteChecklistParser.plainNotes(excludingChecklistFrom: notes), "说明行")

        let toggled = NoteChecklistParser.toggling(lineIndex: items[0].lineIndex, in: notes)
        XCTAssertTrue(NoteChecklistParser.parse(toggled)[0].isChecked)

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let ref = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 0))!

        let enDraft = NaturalLanguageTodoParser.parse("tomorrow 3:30pm Review PR every week !high", referenceDate: ref, calendar: cal)
        XCTAssertEqual(enDraft.title, "Review PR")
        XCTAssertEqual(enDraft.priority, .high)
        XCTAssertEqual(enDraft.recurrence, .weekly)
        let enComps = cal.dateComponents([.day, .hour, .minute], from: enDraft.date!)
        XCTAssertEqual(enComps.day, 26)
        XCTAssertEqual(enComps.hour, 15)
        XCTAssertEqual(enComps.minute, 30)

        let zhRec = NaturalLanguageTodoParser.parse("工作日 9:30 晨会", referenceDate: ref, calendar: cal)
        XCTAssertEqual(zhRec.recurrence, .weekdays)
        XCTAssertEqual(zhRec.title, "晨会")

        let clocks = WorldClockFormatter.entries(
            timeZoneIDs: ["America/Los_Angeles", "Asia/Tokyo"],
            referenceDate: ref,
            localTimeZone: TimeZone(secondsFromGMT: 8 * 3600)!,
            language: .zh
        )
        XCTAssertEqual(clocks.count, 2)
        XCTAssertEqual(clocks[0].city, "旧金山")
        XCTAssertEqual(clocks[1].city, "东京")
        XCTAssertEqual(clocks[1].timeText, "11:00")
    }

    func testSmartGapAdvisorAndSuiteBridge() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let ref = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 0))!
        let m1Start = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 0))!
        let m1End = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 11, minute: 0))!
        let m2Start = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 11, minute: 45))!
        let m2End = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 12, minute: 30))!

        let events = [
            CalendarEvent(id: "g1", title: "早会", startDate: m1Start, endDate: m1End, isAllDay: false, calendar: "工作"),
            CalendarEvent(id: "g2", title: "同步会", startDate: m2Start, endDate: m2End, isAllDay: false, calendar: "工作")
        ]
        let todos = [
            TodoItem(title: "低优杂项", date: ref, priority: .low),
            TodoItem(title: "写季度复盘", date: ref, priority: .high)
        ]

        let rec = SmartGapAdvisor.recommend(events: events, todos: todos, now: ref, calendar: cal)
        XCTAssertNotNil(rec)
        XCTAssertEqual(rec?.todo.title, "写季度复盘")
        XCTAssertEqual(rec?.gapMinutes, 45)
        XCTAssertEqual(rec?.suggestedMinutes, 30)

        // ActivityLogger snapshot decode
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("suite-bridge-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let activityJSON = """
        {
          "version": 1,
          "updatedAt": "2026-12-25T12:00:00Z",
          "today": "2026-12-25",
          "operations": 420,
          "activeSeconds": 7200,
          "focusBlockCount": 5,
          "focusSeconds": 10800,
          "topCategories": [{"name": "编码", "operations": 300, "activeSeconds": 5400}],
          "last7Days": [{"day": "2026-12-25", "operations": 420, "activeSeconds": 14400}]
        }
        """
        let activityFile = tmpDir.appendingPathComponent("activity.json")
        try activityJSON.write(to: activityFile, atomically: true, encoding: .utf8)
        let loadedActivity = SuiteBridge.loadActivityLoggerSnapshot(from: activityFile)
        XCTAssertEqual(loadedActivity?.total7DayActiveMinutes, 240)
        XCTAssertEqual(loadedActivity?.focusMinutes, 180)
        XCTAssertEqual(loadedActivity?.topCategories.first?.name, "编码")

        // ClipStack snapshot fallback
        let clipJSON = """
        {"items":[{"kindRaw":"text","preview":"明天下午3点 发周报 !高","alias":null}]}
        """
        let clipFile = tmpDir.appendingPathComponent("clip.json")
        try clipJSON.write(to: clipFile, atomically: true, encoding: .utf8)
        let clipText = SuiteBridge.loadLatestClipText(clipStackURL: clipFile, fallbackPasteboard: nil)
        XCTAssertEqual(clipText, "明天下午3点 发周报 !高")

        // MarkWrite Markdown export
        let exported = try SuiteBridge.exportMarkdown(content: "# Weekly", fileName: "weekly.md", toFolder: tmpDir.path)
        XCTAssertEqual(try String(contentsOf: exported, encoding: .utf8), "# Weekly")
    }

    @MainActor
    func testCaptureDocumentationScreenshotsIfRequested() throws {
        guard let outputDir = ProcessInfo.processInfo.environment["CALENDARTODO_SCREENSHOT_DIR"],
              !outputDir.isEmpty else {
            return
        }

        let dirURL = URL(fileURLWithPath: outputDir, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let t10 = cal.date(byAdding: .hour, value: 10, to: todayStart)!
        let t1230 = cal.date(byAdding: .minute, value: 12 * 60 + 30, to: todayStart)!
        let t14 = cal.date(byAdding: .hour, value: 14, to: todayStart)!
        let t16 = cal.date(byAdding: .hour, value: 16, to: todayStart)!
        let t18 = cal.date(byAdding: .hour, value: 18, to: todayStart)!

        let mockSettings = AppSettings(userDefaults: defaults, syncLoginItem: false)
        mockSettings.appearanceMode = .light
        mockSettings.language = .zh
        mockSettings.isPinned = true

        let mockVM = AppViewModel(userDefaults: defaults, autoSync: false, settings: mockSettings)
        mockVM.calendarAccess = .granted
        mockVM.remindersAccess = .granted
        mockVM.lastCalendarRefresh = Date()
        let prevDay1 = cal.date(byAdding: .day, value: -1, to: t10)!
        let prevDay2 = cal.date(byAdding: .day, value: -2, to: t14)!
        let prevDay3 = cal.date(byAdding: .day, value: -3, to: t10)!
        let prevDay4 = cal.date(byAdding: .day, value: -4, to: t14)!
        mockVM.calendarEvents = [
            CalendarEvent(id: "p4", title: "需求对齐", startDate: prevDay4, endDate: prevDay4.addingTimeInterval(3600), isAllDay: false, calendar: "工作"),
            CalendarEvent(id: "p3", title: "架构评审", startDate: prevDay3, endDate: prevDay3.addingTimeInterval(5400), isAllDay: false, calendar: "工作"),
            CalendarEvent(id: "p2", title: "客户端同步", startDate: prevDay2, endDate: prevDay2.addingTimeInterval(2700), isAllDay: false, calendar: "工作"),
            CalendarEvent(id: "p1", title: "发布前检查", startDate: prevDay1, endDate: prevDay1.addingTimeInterval(3600), isAllDay: false, calendar: "工作"),
            CalendarEvent(
                id: "m1", title: "产品周会 & v2.0 评审",
                startDate: t10, endDate: t10.addingTimeInterval(3600),
                isAllDay: false, calendar: "工作",
                location: "腾讯会议",
                notes: "入会链接 https://meeting.tencent.com/dm/demo2026"
            ),
            CalendarEvent(
                id: "m2", title: "设计走查 1:1",
                startDate: t14, endDate: t14.addingTimeInterval(2700),
                isAllDay: false, calendar: "设计",
                location: "飞书会议",
                notes: "https://vc.feishu.cn/j/123456"
            ),
            CalendarEvent(
                id: "m3", title: "版本发布准备",
                startDate: t16, endDate: t16.addingTimeInterval(3600),
                isAllDay: false, calendar: "工作"
            )
        ]
        mockVM.todos = [
            TodoItem(title: "完成 CalendarTodo v3.0 发布说明", notes: "- [x] 核对截图\n- [ ] 同步周报到 MarkWrite", date: t18, priority: .high, isCompleted: false, listTitle: "工作", recurrence: .weekly),
            TodoItem(title: "整理桌面小组件交互反馈", date: t1230, priority: .medium, isCompleted: false, listTitle: "产品"),
            TodoItem(title: "核对本周会议纪要", date: t10, priority: .low, isCompleted: true, listTitle: "工作"),
            TodoItem(title: "修复图标 Info.plist", date: prevDay1, priority: .medium, isCompleted: true, listTitle: "工作"),
            TodoItem(title: "实现会前强提醒", date: prevDay2, priority: .high, isCompleted: true, listTitle: "工作")
        ]

        let mockTimer = FocusTimerManager(userDefaults: defaults, enableSystemAlerts: false)
        let todayKey = FocusTimerManager.dayKey(for: Date())
        mockTimer.dailyStats = [
            FocusTimerManager.dayKey(for: cal.date(byAdding: .day, value: -5, to: todayStart)!): FocusDayStats(sessions: 2, totalMinutes: 50),
            FocusTimerManager.dayKey(for: cal.date(byAdding: .day, value: -4, to: todayStart)!): FocusDayStats(sessions: 3, totalMinutes: 75),
            FocusTimerManager.dayKey(for: cal.date(byAdding: .day, value: -3, to: todayStart)!): FocusDayStats(sessions: 3, totalMinutes: 75),
            FocusTimerManager.dayKey(for: cal.date(byAdding: .day, value: -2, to: todayStart)!): FocusDayStats(sessions: 4, totalMinutes: 100),
            FocusTimerManager.dayKey(for: cal.date(byAdding: .day, value: -1, to: todayStart)!): FocusDayStats(sessions: 2, totalMinutes: 50),
            todayKey: FocusDayStats(sessions: 3, totalMinutes: 75)
        ]

        // 1. Light Today Sidebar (rendered without NSScrollView so ImageRenderer captures full content cleanly)
        let todayEvents = mockVM.eventsToday()
        let todayTodos = mockVM.todosToday()
        let doneCount = todayTodos.filter(\.isCompleted).count
        let lightView = ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                HeaderBar(showSettings: .constant(false), showInsights: .constant(false))
                    .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)
                HStack(spacing: 4) {
                    ForEach(AppTab.allCases, id: \.self) { tab in
                        HStack(spacing: 6) {
                            Image(systemName: tab.icon).font(.system(size: 12, weight: .medium))
                            Text(L10n.tabTitle(tab, language: .zh))
                                .font(.system(size: 13, weight: tab == .today ? .semibold : .regular))
                        }
                        .foregroundColor(tab == .today ? .accentColor : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(tab == .today ? Color.accentColor.opacity(0.13) : Color.clear, in: Capsule())
                    }
                }
                .padding(4)
                .background(Color.primary.opacity(0.05), in: Capsule())
                .padding(.horizontal, 18).padding(.bottom, 10)
                Divider().opacity(0.12)
                VStack(alignment: .leading, spacing: 10) {
                    TodaySummaryCard(
                        events: todayEvents.count,
                        done: doneCount,
                        total: todayTodos.count,
                        overdue: 0,
                        progress: Double(doneCount) / Double(max(1, todayTodos.count)),
                        focusStats: mockTimer.todayStats,
                        language: .zh,
                        copiedReport: false,
                        onCopyReport: {}
                    )
                    SectionLabel(text: "日程", icon: "calendar", color: .blue)
                    ForEach(todayEvents.prefix(2)) { EventRow(event: $0) }
                    SectionLabel(text: "待办", icon: "checkmark.circle", color: .green)
                    ForEach(todayTodos.prefix(2)) { TodoDetailRow(item: $0) }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18).padding(.vertical, 14)
            }
            VoiceButton().padding(18)
        }
        .environmentObject(mockVM)
        .environmentObject(mockSettings)
        .environmentObject(mockTimer)
        .frame(width: 360, height: 680)
        .background(Color(red: 0.97, green: 0.98, blue: 1.0), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.black.opacity(0.08), lineWidth: 1))
        .clipped()
        .padding(24)
        .background(
            LinearGradient(
                colors: [Color(red: 0.85, green: 0.91, blue: 1.0), Color(red: 0.93, green: 0.95, blue: 0.99)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        )
        .environment(\.colorScheme, .light)
        try renderPNG(lightView, to: dirURL.appendingPathComponent("today-light.png"))

        // 2. Dark Focus + Timeline Sidebar
        mockSettings.appearanceMode = .dark
        mockTimer.start(todo: mockVM.todos[0], durationMinutes: 25)
        mockTimer.remainingSeconds = 18 * 60 + 42
        mockTimer.togglePause()
        let darkView = VStack(spacing: 0) {
            HeaderBar(showSettings: .constant(false), showInsights: .constant(false))
                .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 10)
            FocusTimerBanner()
                .padding(.horizontal, 18).padding(.bottom, 10)
            Divider().opacity(0.15)
            DayTimelineView(events: todayEvents, todos: todayTodos, language: .zh) { _ in }
                .padding(.horizontal, 16).padding(.vertical, 10)
            Spacer(minLength: 0)
        }
        .environmentObject(mockVM)
        .environmentObject(mockSettings)
        .environmentObject(mockTimer)
        .frame(width: 360, height: 680, alignment: .top)
        .background(Color(red: 0.13, green: 0.14, blue: 0.17), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.1), lineWidth: 1))
        .clipped()
        .padding(24)
        .background(
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.10, blue: 0.18), Color(red: 0.14, green: 0.12, blue: 0.22)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        )
        .environment(\.colorScheme, .dark)
        try renderPNG(darkView, to: dirURL.appendingPathComponent("timeline-dark.png"))

        // 3. 7-Day Time Insights (with ActivityLogger Suite Overlay + MarkWrite Export)
        mockSettings.appearanceMode = .light
        let mockActivity = ActivityLoggerBridgeSnapshot(
            version: 1,
            updatedAt: "2026-12-25T20:00:00Z",
            today: todayKey,
            operations: 1280,
            activeSeconds: 18600,
            focusBlockCount: 9,
            focusSeconds: 21600,
            topCategories: [
                .init(name: "编码", operations: 780, activeSeconds: 12600),
                .init(name: "文档", operations: 320, activeSeconds: 4200)
            ],
            last7Days: [
                .init(day: todayKey, operations: 1280, activeSeconds: 75600)
            ],
            hourlyActiveMinutes: [0,0,0,0,0,0,0,0,12,48,54,42,15,20,52,58,46,34,12,8,38,44,24,6]
        )
        let insightsView = InsightsView(isPresented: .constant(true), previewActivitySnapshot: mockActivity)
            .environmentObject(mockVM)
            .environmentObject(mockSettings)
            .environmentObject(mockTimer)
            .background(Color(NSColor.windowBackgroundColor), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.primary.opacity(0.08), lineWidth: 1))
            .padding(24)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.90, green: 0.94, blue: 1.0), Color(red: 0.96, green: 0.95, blue: 0.99)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            .environment(\.colorScheme, .light)
        try renderPNG(insightsView, to: dirURL.appendingPathComponent("insights.png"))
    }

    @MainActor
    private func renderPNG<V: View>(_ view: V, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        guard let cgImage = renderer.cgImage else {
            XCTFail("Failed to render screenshot at \(url.lastPathComponent)")
            return
        }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            XCTFail("Failed to encode PNG for \(url.lastPathComponent)")
            return
        }
        try data.write(to: url)
    }

    func testThreeInOneWeeklyReportAndMarkWriteBridge() throws {
        let insights = TimeInsightsAnalyzer.weeklySummary(events: [], todos: [], focusDailyStats: [:], language: .zh)
        let activity = ActivityLoggerBridgeSnapshot(
            version: 1, updatedAt: "2026-12-25T20:00:00Z", today: "2026-12-25",
            operations: 600, activeSeconds: 7200, focusBlockCount: 4, focusSeconds: 7200,
            topCategories: [.init(name: "文档", operations: 300, activeSeconds: 4200)],
            last7Days: [.init(day: "2026-12-25", operations: 600, activeSeconds: 7200)]
        )
        let markWrite = MarkWriteBridgeSnapshot(
            version: 1, updatedAt: "2026-12-25T20:00:00Z", today: "2026-12-25",
            workspaceName: "潮汐邮局", activeDocumentName: "01.md",
            todayWordsDelta: 1280, activeDocumentWords: 4500, writingMinutes: 45
        )
        let md = ReportExporter.weeklyMarkdown(
            insights: insights,
            activitySnapshot: activity,
            markWriteSnapshot: markWrite,
            language: .zh
        )
        XCTAssertTrue(md.contains("ActivityLogger 实际节奏"))
        XCTAssertTrue(md.contains("MarkWrite 创作产出"))
        XCTAssertTrue(md.contains("潮汐邮局"))
        XCTAssertTrue(md.contains("+1280 字"))

        // 今日收工手记（三方数据融合）
        let dailyMD = ReportExporter.dailyMarkdown(
            events: [],
            todos: [],
            focusStats: FocusDayStats(sessions: 2, totalMinutes: 50),
            activitySnapshot: activity,
            markWriteSnapshot: markWrite,
            language: .zh
        )
        XCTAssertTrue(dailyMD.contains("ActivityLogger 今日节奏"))
        XCTAssertTrue(dailyMD.contains("MarkWrite 创作产出"))
        XCTAssertTrue(dailyMD.contains("+1280 字"))

        let openURL = SuiteBridge.markWriteOpenURL(for: URL(fileURLWithPath: "/tmp/周报.md"))
        XCTAssertEqual(openURL?.scheme, "markwrite")
        XCTAssertEqual(openURL?.host, "open")

        // 绑定墨写章节 + 实时字数统计与进度条
        let tmpMd = FileManager.default.temporaryDirectory.appendingPathComponent("ct-chapter-\(UUID().uuidString).md")
        defer { try? FileManager.default.removeItem(at: tmpMd) }
        try "# 第一章\n\n海风吹过邮局石阶，hello world 123。".write(to: tmpMd, atomically: true, encoding: .utf8)
        let notes = "记得润色结尾\n墨写: \(tmpMd.path)\n目标: 20"
        let binding = MarkWriteChapterParser.parse(from: notes)
        XCTAssertEqual(binding?.fileURL.path, tmpMd.path)
        XCTAssertEqual(binding?.targetWords, 20)
        // 11 CJK chars (第一章海风吹过邮局石阶) + 3 words (hello, world, 123) = 14
        XCTAssertEqual(binding?.currentWords, 14)
        XCTAssertEqual(binding?.progress ?? 0, 0.7, accuracy: 0.01)
        XCTAssertEqual(MarkWriteChapterParser.strippingBindingLines(from: notes), "记得润色结尾")
    }

    @MainActor
    func testSuiteAppearanceSync() {
        let suiteName = "calendartodo.appearance.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(userDefaults: defaults, syncLoginItem: false)
        settings.syncSuiteAppearance = true
        settings.applyRemoteAppearance("dark")
        XCTAssertEqual(settings.appearanceMode, .dark)
        settings.applyRemoteAppearance("light")
        XCTAssertEqual(settings.appearanceMode, .light)
        settings.applyRemoteAppearance("system")
        XCTAssertEqual(settings.appearanceMode, .system)
        settings.applyRemoteAppearance("invalid")
        XCTAssertEqual(settings.appearanceMode, .system)

        settings.syncSuiteAppearance = false
        settings.applyRemoteAppearance("dark")
        XCTAssertEqual(settings.appearanceMode, .system)
    }

    func testEventParserDurationWordBoundaries() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let ref = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10, minute: 0))!

        let h2 = NaturalLanguageEventParser.parse("2026h2 季度规划", referenceDate: ref, calendar: cal)
        XCTAssertTrue(h2.title.contains("2026h2"))
        XCTAssertEqual(Int(h2.endDate.timeIntervalSince(h2.startDate) / 60), 60)

        let ms = NaturalLanguageEventParser.parse("优化 30ms 延迟", referenceDate: ref, calendar: cal)
        XCTAssertTrue(ms.title.contains("30ms"))
        XCTAssertEqual(Int(ms.endDate.timeIntervalSince(ms.startDate) / 60), 60)

        let realDur = NaturalLanguageEventParser.parse("需求评审 45m", referenceDate: ref, calendar: cal)
        XCTAssertEqual(Int(realDur.endDate.timeIntervalSince(realDur.startDate) / 60), 45)
    }

    func testPerformanceBenchmarks() throws {
        guard ProcessInfo.processInfo.environment["PERF_BENCH"] == "1" else {
            throw XCTSkip("设置 PERF_BENCH=1 运行性能基准测试")
        }
        let cal = Calendar.current
        let base = cal.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!

        // 1. NLP Todo + Event parsing 500 times
        let tNLP0 = CFAbsoluteTimeGetCurrent()
        var parsedChars = 0
        for i in 0..<500 {
            let td = NaturalLanguageTodoParser.parse("明天下午3:30 评审第\(i)期架构方案 每周 !高", referenceDate: base, calendar: cal)
            let ev = NaturalLanguageEventParser.parse("明天 14:00-15:30 需求对齐 @会议室A 45m", referenceDate: base, calendar: cal)
            parsedChars += td.title.count + ev.title.count
        }
        let nlp500Ms = (CFAbsoluteTimeGetCurrent() - tNLP0) * 1000
        XCTAssertGreaterThan(parsedChars, 0)

        // 2. MeetingLinkExtractor 500 events
        let events: [CalendarEvent] = (0..<500).map { i in
            let start = base.addingTimeInterval(Double((i % 30) * 3600))
            return CalendarEvent(
                id: "ev-\(i)",
                title: "项目同步会 #\(i)",
                startDate: start,
                endDate: start.addingTimeInterval(2700),
                isAllDay: false,
                calendar: "工作",
                notes: i % 3 == 0 ? "入会链接：https://meeting.tencent.com/dm/abc\(i) 请提前5分钟进场" : "常规内部同步议程说明"
            )
        }
        let tLink0 = CFAbsoluteTimeGetCurrent()
        var linkCount = 0
        for ev in events {
            if MeetingLinkExtractor.extract(from: ev) != nil { linkCount += 1 }
        }
        let links500Ms = (CFAbsoluteTimeGetCurrent() - tLink0) * 1000
        XCTAssertGreaterThan(linkCount, 0)

        // 3. TimeInsightsAnalyzer.weeklySummary 18x (was 1 single InsightsView.body!)
        let todos: [TodoItem] = (0..<300).map { i in
            let dayOffset = (i % 7) - 3
            let dueDate = base.addingTimeInterval(TimeInterval(dayOffset * 86400))
            let prio: Priority = i % 3 == 0 ? .high : .medium
            return TodoItem(
                title: "推进核心模块 #\(i)",
                notes: "备注说明\n- [ ] 检查清单1\n- [x] 检查清单2",
                date: dueDate,
                priority: prio,
                isCompleted: i % 2 == 0
            )
        }
        let tIns0 = CFAbsoluteTimeGetCurrent()
        var totalMeetings = 0
        for _ in 0..<18 {
            totalMeetings += TimeInsightsAnalyzer.weeklySummary(
                events: events, todos: todos, focusDailyStats: [:], referenceDate: base, calendar: cal, language: .zh
            ).totalMeetingMinutes
        }
        let insights18Ms = (CFAbsoluteTimeGetCurrent() - tIns0) * 1000
        XCTAssertGreaterThan(totalMeetings, 0)

        // 4. MarkWriteChapterParser wordCount on 100KB Chinese+English Markdown (repeated 5x)
        let tmpMd = FileManager.default.temporaryDirectory.appendingPathComponent("ct-perf-\(UUID().uuidString).md")
        let mdBody = String(repeating: "# 章节标题\n\n海风吹过潮汐邮局的石阶，Swift native macOS ecosystem performance 2026。\n\n", count: 1000)
        try mdBody.write(to: tmpMd, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tmpMd) }
        let bindingNote = "墨写: \(tmpMd.path)\n目标: 50000"
        let tWord0 = CFAbsoluteTimeGetCurrent()
        var wordsSum = 0
        for _ in 0..<5 {
            wordsSum += MarkWriteChapterParser.parse(from: bindingNote)?.currentWords ?? 0
        }
        let words5Ms = (CFAbsoluteTimeGetCurrent() - tWord0) * 1000
        XCTAssertGreaterThan(wordsSum, 0)

        print(String(format: "PERF_CT | nlp500=%.2fms | links500=%.2fms | insights18=%.2fms | chapterWords5=%.2fms",
                     nlp500Ms, links500Ms, insights18Ms, words5Ms))
    }

    func testChineseCalendarFestivalsAndStatutoryBadges() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        func makeDate(_ y: Int, _ m: Int, _ d: Int) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
        }

        // 2026-01-01 New Year's Day (休)
        let newYear = ChineseCalendarHelper.info(for: makeDate(2026, 1, 1), calendar: cal)
        XCTAssertEqual(newYear.subtitle, "元旦")
        XCTAssertTrue(newYear.isFestival)
        XCTAssertEqual(newYear.badge, .holiday)

        // 2026-02-17 Spring Festival (春节 · 休)
        let springFestival = ChineseCalendarHelper.info(for: makeDate(2026, 2, 17), calendar: cal)
        XCTAssertEqual(springFestival.subtitle, "春节")
        XCTAssertTrue(springFestival.isFestival)
        XCTAssertEqual(springFestival.badge, .holiday)

        // 2026-02-16 Lunar New Year's Eve (除夕 · 休)
        let eve = ChineseCalendarHelper.info(for: makeDate(2026, 2, 16), calendar: cal)
        XCTAssertEqual(eve.subtitle, "除夕")
        XCTAssertTrue(eve.isFestival)
        XCTAssertEqual(eve.badge, .holiday)

        // 2026-02-14 Adjusted Workday (班)
        let workday = ChineseCalendarHelper.info(for: makeDate(2026, 2, 14), calendar: cal)
        XCTAssertEqual(workday.badge, .workday)
        XCTAssertFalse(workday.subtitle.isEmpty)

        // 2026-10-01 National Day (国庆 · 休)
        let nationalDay = ChineseCalendarHelper.info(for: makeDate(2026, 10, 1), calendar: cal)
        XCTAssertEqual(nationalDay.subtitle, "国庆")
        XCTAssertEqual(nationalDay.badge, .holiday)

        // 24 Solar Terms
        XCTAssertEqual(ChineseCalendarHelper.solarTerm(year: 2026, month: 2, day: 4), "立春")
        XCTAssertEqual(ChineseCalendarHelper.solarTerm(year: 2026, month: 4, day: 5), "清明")
        XCTAssertEqual(ChineseCalendarHelper.solarTerm(year: 2026, month: 6, day: 21), "夏至")
        XCTAssertEqual(ChineseCalendarHelper.solarTerm(year: 2026, month: 12, day: 22), "冬至")
        let banner = ChineseCalendarHelper.todayBannerText(for: makeDate(2026, 12, 22), calendar: cal)
        XCTAssertTrue(banner.contains("农历"))
        XCTAssertTrue(banner.contains("今日冬至"))
        XCTAssertEqual(ChineseCalendarHelper.nextFestivalCountdown(from: makeDate(2026, 12, 22), calendar: cal), "距元旦 10 天")
    }

    func testAmbientNoiseProfilesToggleCleanly() {
        let gen = AmbientNoiseGenerator()
        for profile in AmbientSoundProfile.allCases {
            gen.start(profile: profile)
            XCTAssertTrue(gen.isPlaying)
            XCTAssertEqual(gen.profile, profile)
            gen.stop()
            XCTAssertFalse(gen.isPlaying)
        }
    }

    func testWidgetSnapshotCarriesPorcelainLunarInfoAndDecodesLegacyJSON() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let winterSolstice = cal.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 12))!
        let label = ChineseCalendarHelper.widgetLunarLabel(for: winterSolstice, calendar: cal)
        XCTAssertTrue(label.contains("冬至"))

        let legacyJSON = """
        {"updatedAt":0,"events":[],"todos":[],"completedToday":1,"totalToday":3,"overdueCount":0}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(CalendarTodoWidgetSnapshot.self, from: legacyJSON)
        XCTAssertEqual(decoded.completedToday, 1)
        XCTAssertNil(decoded.lunarLabel)
        XCTAssertNil(decoded.festivalCountdown)

        let future = cal.date(byAdding: .day, value: 15, to: winterSolstice)!
        let past = cal.date(byAdding: .day, value: -3, to: winterSolstice)!
        let labelCustom = CountdownEvent.nextCountdownLabel(
            from: winterSolstice,
            events: [
                CountdownEvent(title: "已过期", targetDate: past),
                CountdownEvent(title: "交稿", targetDate: future),
            ],
            calendar: cal
        )
        XCTAssertEqual(labelCustom, "距交稿 15 天")
        XCTAssertEqual(
            CountdownEvent.nextCountdownLabel(
                from: winterSolstice,
                events: [CountdownEvent(title: "定稿日", targetDate: winterSolstice)],
                calendar: cal
            ),
            "今日 · 定稿日"
        )
    }

    func testWave9FreeSlotFormatterPlainChatReportAndChecklistImport() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        // 2026-09-30 (Wed) 09:00; 10/1-10/7 are China National Day statutory holidays!
        let ref = cal.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 9, minute: 0))!
        let busyStart = cal.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 10, minute: 0))!
        let busyEnd = cal.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 11, minute: 30))!
        let meeting = CalendarEvent(
            id: "m1",
            title: "项目评审",
            startDate: busyStart,
            endDate: busyEnd,
            isAllDay: false,
            calendar: "工作"
        )
        let slots = FreeSlotFormatter.computeFreeSlots(events: [meeting], from: ref, workdays: 2, calendar: cal)
        XCTAssertEqual(slots.count, 2)
        XCTAssertTrue(slots[0].dayLabel.contains("今天"))
        XCTAssertTrue(slots[0].ranges.contains("09:30-10:00"))
        XCTAssertTrue(slots[0].ranges.contains("11:30-18:30"))
        // Second workday must skip 10/1..10/7 National Day holiday and land on 10/8!
        XCTAssertTrue(slots[1].dayLabel.contains("10/8"), "Expected 10/8 after statutory holiday, got \(slots[1].dayLabel)")

        let polite = FreeSlotFormatter.formatAvailability(events: [meeting], from: ref, tone: .polite, calendar: cal)
        XCTAssertTrue(polite.contains("你好"))
        XCTAssertTrue(polite.contains("11:30-18:30"))

        let chat = ReportExporter.dailyPlainChatText(
            date: ref,
            events: [meeting],
            todos: [
                TodoItem(title: "交付版本方案", date: ref, isCompleted: true),
                TodoItem(title: "同步上线清单", date: ref, isCompleted: false),
            ],
            focusStats: FocusDayStats(sessions: 2, totalMinutes: 50)
        )
        XCTAssertTrue(chat.contains("【今日工作同步"))
        XCTAssertTrue(chat.contains("交付版本方案"))
        XCTAssertTrue(chat.contains("同步上线清单"))
        XCTAssertFalse(chat.contains("##"))
        XCTAssertFalse(chat.contains("**"))

        let imported = MeetingNotesChecklistImporter.parse("产品评审行动项\n1. 确认交互稿\n- 补充边界用例\n• 周五前发版")
        XCTAssertEqual(imported?.title, "产品评审行动项")
        XCTAssertTrue(imported?.notes.contains("- [ ] 确认交互稿") == true)
        XCTAssertTrue(imported?.notes.contains("- [ ] 补充边界用例") == true)
        XCTAssertTrue(imported?.notes.contains("- [ ] 周五前发版") == true)

        // Wave 11: 批量改期 6 秒撤销快照校验
        let originalDate = cal.date(byAdding: .day, value: -1, to: Date())!
        let suite = "ct.undo.test.\(UUID().uuidString)"
        let defs = UserDefaults(suiteName: suite)!
        defer { defs.removePersistentDomain(forName: suite) }
        let vm = AppViewModel(userDefaults: defs, autoSync: false)
        vm.todos = [TodoItem(title: "测试撤回待办", date: originalDate, isCompleted: false)]
        let moved = vm.postponeOverdueTodos(dayOffset: 0, hour: 18)
        XCTAssertEqual(moved, 1)
        XCTAssertNotNil(vm.lastBatchUndo)
        let restored = vm.undoLastBatchReschedule()
        XCTAssertEqual(restored, 1)
        XCTAssertNil(vm.lastBatchUndo)
        XCTAssertEqual(vm.todos[0].date.timeIntervalSince1970, originalDate.timeIntervalSince1970, accuracy: 1.0)

        // Wave 13: Workbench project.activated payload parser
        XCTAssertEqual(
            SuiteBridge.projectName(fromActivatedUserInfo: ["projectName": "  素序生态  "]),
            "素序生态"
        )
        XCTAssertNil(SuiteBridge.projectName(fromActivatedUserInfo: ["projectName": "   "]))

        // Wave 14: Quick focus, Workbench deep-link & 0o600 widget snapshot
        let ft = FocusTimerManager(userDefaults: defs, enableSystemAlerts: false)
        ft.startQuickFocus(title: "潮汐邮局", durationMinutes: 15)
        XCTAssertTrue(ft.isActive)
        XCTAssertEqual(ft.activeTodo?.title, "潮汐邮局")
        XCTAssertEqual(ft.totalSeconds, 900)
        ft.stop()

        XCTAssertEqual(SuiteBridge.workbenchURL(projectName: "潮汐邮局")?.scheme, "suworkbench")
        XCTAssertEqual(SuiteBridge.workbenchURL(projectName: nil)?.absoluteString, "suworkbench://home")

        let snapDir = FileManager.default.temporaryDirectory.appendingPathComponent("ct-perm-\(UUID().uuidString)")
        let snapFile = snapDir.appendingPathComponent("widget-snapshot.json")
        defer { try? FileManager.default.removeItem(at: snapDir) }
        CalendarTodoWidgetSnapshot(
            updatedAt: Date(),
            events: [],
            todos: [],
            completedToday: 0,
            totalToday: 1,
            overdueCount: 0
        ).save(to: snapFile)
        let attrs = try? FileManager.default.attributesOfItem(atPath: snapFile.path)
        let mode = (attrs?[.posixPermissions] as? NSNumber)?.intValue ?? 0
        XCTAssertEqual(mode & 0o777, 0o600)
    }
}
