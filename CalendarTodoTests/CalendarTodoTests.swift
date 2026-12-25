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
}
