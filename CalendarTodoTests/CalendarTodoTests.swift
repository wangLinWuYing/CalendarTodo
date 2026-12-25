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
}
