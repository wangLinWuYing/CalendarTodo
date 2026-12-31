import Foundation
import EventKit
import AppKit
import WidgetKit

enum CalendarAccessState {
    case unknown
    case requesting
    case granted
    case denied
    case failed(String)

    var message: String {
        message(subject: "日历")
    }

    func message(subject: String) -> String {
        switch self {
        case .unknown: return "\(subject)尚未同步"
        case .requesting: return "正在请求\(subject)权限"
        case .granted: return "\(subject)已同步"
        case .denied: return "未获得\(subject)权限"
        case .failed(let text): return text
        }
    }

    var needsAttention: Bool {
        switch self {
        case .unknown, .denied, .failed:
            return true
        case .requesting, .granted:
            return false
        }
    }
}

struct TodoBatchUndoSnapshot {
    let summary: String
    let previousDates: [(id: UUID, date: Date)]
}

class AppViewModel: ObservableObject {
    @Published var lastBatchUndo: TodoBatchUndoSnapshot? = nil
    /// 当前从素序工作台（Personal Workbench）同步过来的活动项目名（仅内存态）
    @Published var activeSuiteProjectName: String? = nil
    private var batchUndoClearWork: DispatchWorkItem?
    @Published var todos: [TodoItem] = [] {
        didSet {
            todosRevision &+= 1
            invalidateTodoCache()
        }
    }
    @Published var calendarEvents: [CalendarEvent] = [] {
        didSet {
            eventsRevision &+= 1
            invalidateEventCache()
        }
    }
    @Published var availableCalendars: [CalendarSourceInfo] = []
    @Published var availableReminderLists: [ReminderListInfo] = []
    @Published var calendarAccess: CalendarAccessState = .unknown
    @Published var remindersAccess: CalendarAccessState = .unknown
    @Published var lastCalendarRefresh: Date?
    @Published var lastRemindersRefresh: Date?
    @Published var lastSyncError: String?
    @Published var dayTick: Date = Date() {
        didSet {
            invalidateTodoCache()
            invalidateEventCache()
        }
    }

    private var todosRevision: Int = 0
    private var eventsRevision: Int = 0
    private var cachedHiddenCalendarIDs: Set<String>?
    private var cachedVisibleEvents: [CalendarEvent]?
    private var cachedEventsByDay: [Date: [CalendarEvent]]?
    private var cachedTodosByDay: [Date: [TodoItem]]?
    private var cachedTodosPending: [TodoItem]?
    private var cachedTodosCompleted: [TodoItem]?
    private var cachedTodosOverdue: [TodoItem]?
    private var cachedOverdueDayKey: String?
    private var widgetSyncWorkItem: DispatchWorkItem?
    private static let widgetSyncQueue = DispatchQueue(label: "com.local.CalendarTodo.widgetSync", qos: .utility)

    private func invalidateEventCache() {
        cachedHiddenCalendarIDs = nil
        cachedVisibleEvents = nil
        cachedEventsByDay = nil
    }

    private func invalidateTodoCache() {
        cachedTodosByDay = nil
        cachedTodosPending = nil
        cachedTodosCompleted = nil
        cachedTodosOverdue = nil
        cachedOverdueDayKey = nil
    }

    private let todosKey = "todos_data"
    private let userDefaults: UserDefaults
    private weak var settings: AppSettings?
    private let eventStore = EKEventStore()
    private var remindersFetchGeneration: Int = 0
    private var storeObserver: NSObjectProtocol?
    private var dayChangeObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var externalTodoObserver: NSObjectProtocol?
    private var widgetToggleObserver: NSObjectProtocol?
    private var projectActivatedObserver: NSObjectProtocol?
    private var refreshDebounceWorkItem: DispatchWorkItem?
    private var midnightTimer: Timer?

    init(userDefaults: UserDefaults = .standard, autoSync: Bool = true, settings: AppSettings? = nil) {
        self.userDefaults = userDefaults
        self.settings = settings
        load()
        if autoSync {
            requestCalendarAccess()
            requestRemindersAccess()
            installObservers()
            scheduleMidnightRefresh()
        }
    }

    deinit {
        if let storeObserver { NotificationCenter.default.removeObserver(storeObserver) }
        if let dayChangeObserver { NotificationCenter.default.removeObserver(dayChangeObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        if let externalTodoObserver { DistributedNotificationCenter.default().removeObserver(externalTodoObserver) }
        if let widgetToggleObserver { DistributedNotificationCenter.default().removeObserver(widgetToggleObserver) }
        if let projectActivatedObserver { DistributedNotificationCenter.default().removeObserver(projectActivatedObserver) }
        refreshDebounceWorkItem?.cancel()
        midnightTimer?.invalidate()
    }

    // MARK: - Live Observers & Midnight Refresh

    private func installObservers() {
        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleDebouncedSync()
        }

        dayChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleDayBoundaryPassed()
        }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleDayBoundaryPassed()
        }

        externalTodoObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.local.CalendarTodo.ExternalTodoAdded"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.load()
            self?.syncWidgetSnapshot()
        }

        widgetToggleObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.local.CalendarTodo.WidgetToggleTodo"),
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self,
                  let idString = note.object as? String,
                  let uuid = UUID(uuidString: idString),
                  let item = self.todos.first(where: { $0.id == uuid }) else { return }
            self.toggleComplete(item)
        }

        if activeSuiteProjectName == nil, let hydrated = SuiteBridge.readWorkbenchActiveProject() {
            activeSuiteProjectName = hydrated
        }

        projectActivatedObserver = DistributedNotificationCenter.default().addObserver(
            forName: SuiteBridge.EventName.projectActivated,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let name = SuiteBridge.projectName(fromActivatedUserInfo: note.userInfo) else { return }
            self?.activeSuiteProjectName = name
        }
    }

    private func scheduleDebouncedSync() {
        refreshDebounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if case .granted = self.calendarAccess { self.fetchEvents() }
            if case .granted = self.remindersAccess { self.fetchReminders() }
        }
        refreshDebounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func scheduleMidnightRefresh() {
        midnightTimer?.invalidate()
        let cal = Calendar.current
        let now = Date()
        guard let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) else { return }
        let interval = max(5, tomorrow.timeIntervalSince(now) + 1)
        midnightTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            self?.handleDayBoundaryPassed()
        }
    }

    private func handleDayBoundaryPassed() {
        dayTick = Date()
        scheduleDebouncedSync()
        scheduleMidnightRefresh()
    }

    // MARK: - Calendar

    func requestCalendarAccess() {
        calendarAccess = .requesting
        if #available(macOS 14.0, *) {
            eventStore.requestFullAccessToEvents { [weak self] granted, error in
                DispatchQueue.main.async { self?.handleCalendarAccess(granted: granted, error: error) }
            }
        } else {
            eventStore.requestAccess(to: .event) { [weak self] granted, error in
                DispatchQueue.main.async { self?.handleCalendarAccess(granted: granted, error: error) }
            }
        }
    }

    func refreshCalendar() {
        switch calendarAccess {
        case .granted:
            fetchEvents()
        case .requesting:
            break
        default:
            requestCalendarAccess()
        }
    }

    func refreshAll() {
        let now = Date()
        if !Calendar.current.isDate(dayTick, inSameDayAs: now) {
            dayTick = now
        }
        refreshCalendar()
        refreshReminders()
    }

    func fetchEvents() {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -30, to: todayStart) ?? todayStart
        let end = cal.date(byAdding: .day, value: 90, to: todayStart) ?? todayStart
        let pred = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)

        availableCalendars = eventStore.calendars(for: .event)
            .map { CalendarSourceInfo(id: $0.calendarIdentifier, title: $0.title, colorHex: nil) }
            .sorted { $0.title.localizedCompare($1.title) == .orderedAscending }

        calendarEvents = eventStore.events(matching: pred).map { ek in
            let rawID = ek.eventIdentifier ?? UUID().uuidString
            let occurrenceID = "\(rawID)_\(Int(ek.startDate.timeIntervalSince1970))"
            return CalendarEvent(
                id: occurrenceID,
                eventIdentifier: rawID,
                title: ek.title ?? "(无标题)",
                startDate: ek.startDate,
                endDate: ek.endDate,
                isAllDay: ek.isAllDay,
                calendar: ek.calendar?.title ?? "",
                calendarIdentifier: ek.calendar?.calendarIdentifier ?? "",
                color: ek.calendar?.cgColor,
                location: ek.location ?? "",
                notes: ek.notes ?? "",
                url: ek.url
            )
        }.sorted { $0.startDate < $1.startDate }
        calendarAccess = .granted
        lastCalendarRefresh = Date()
        syncWidgetSnapshot()
    }

    var visibleCalendarEvents: [CalendarEvent] {
        let hidden = settings?.hiddenCalendarIDs ?? []
        if let cached = cachedVisibleEvents, cachedHiddenCalendarIDs == hidden {
            return cached
        }
        let filtered: [CalendarEvent]
        if hidden.isEmpty {
            filtered = calendarEvents
        } else {
            filtered = calendarEvents.filter { $0.calendarIdentifier.isEmpty || !hidden.contains($0.calendarIdentifier) }
        }
        cachedHiddenCalendarIDs = hidden
        cachedVisibleEvents = filtered
        cachedEventsByDay = nil
        return filtered
    }

    private func ensureEventsByDay() -> [Date: [CalendarEvent]] {
        let visible = visibleCalendarEvents
        if let cached = cachedEventsByDay {
            return cached
        }
        let cal = Calendar.current
        var map: [Date: [CalendarEvent]] = [:]
        for event in visible {
            let startDay = cal.startOfDay(for: event.startDate)
            map[startDay, default: []].append(event)
            let endAnchor = event.endDate.addingTimeInterval(-1)
            if endAnchor > startDay {
                let endDay = cal.startOfDay(for: endAnchor)
                var cursor = cal.date(byAdding: .day, value: 1, to: startDay)
                var guardCount = 0
                while let day = cursor, day <= endDay, guardCount < 90 {
                    map[day, default: []].append(event)
                    cursor = cal.date(byAdding: .day, value: 1, to: day)
                    guardCount += 1
                }
            }
        }
        cachedEventsByDay = map
        return map
    }

    private func ensureTodosByDay() -> [Date: [TodoItem]] {
        if let cached = cachedTodosByDay {
            return cached
        }
        let cal = Calendar.current
        var map: [Date: [TodoItem]] = [:]
        for todo in todos {
            let day = cal.startOfDay(for: todo.date)
            map[day, default: []].append(todo)
        }
        for key in map.keys {
            map[key]?.sort { $0.priority.rawValue > $1.priority.rawValue }
        }
        cachedTodosByDay = map
        return map
    }

    func hasEvents(on date: Date) -> Bool {
        let dayStart = Calendar.current.startOfDay(for: date)
        return !(ensureEventsByDay()[dayStart]?.isEmpty ?? true)
    }

    func hasTodos(on date: Date) -> Bool {
        let dayStart = Calendar.current.startOfDay(for: date)
        return !(ensureTodosByDay()[dayStart]?.isEmpty ?? true)
    }

    func events(on date: Date) -> [CalendarEvent] {
        let dayStart = Calendar.current.startOfDay(for: date)
        return ensureEventsByDay()[dayStart] ?? []
    }

    func eventsToday() -> [CalendarEvent] {
        events(on: Date())
    }

    func eventsUpcoming() -> [CalendarEvent] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!
        let weekEnd = cal.date(byAdding: .day, value: 8, to: todayStart)!
        return visibleCalendarEvents.filter { $0.startDate >= tomorrowStart && $0.startDate < weekEnd }
    }

    private func handleCalendarAccess(granted: Bool, error: Error?) {
        if let error {
            calendarAccess = .failed("日历同步失败：\(error.localizedDescription)")
            return
        }
        guard granted else {
            calendarAccess = .denied
            return
        }
        fetchEvents()
    }

    // MARK: - Reminders

    func requestRemindersAccess() {
        remindersAccess = .requesting
        if #available(macOS 14.0, *) {
            eventStore.requestFullAccessToReminders { [weak self] granted, error in
                DispatchQueue.main.async { self?.handleRemindersAccess(granted: granted, error: error) }
            }
        } else {
            eventStore.requestAccess(to: .reminder) { [weak self] granted, error in
                DispatchQueue.main.async { self?.handleRemindersAccess(granted: granted, error: error) }
            }
        }
    }

    func refreshReminders() {
        switch remindersAccess {
        case .granted:
            fetchReminders()
        case .requesting:
            break
        default:
            requestRemindersAccess()
        }
    }

    private func handleRemindersAccess(granted: Bool, error: Error?) {
        if let error {
            remindersAccess = .failed("提醒事项同步失败：\(error.localizedDescription)")
            return
        }
        guard granted else {
            remindersAccess = .denied
            return
        }
        fetchReminders()
    }

    private func fetchReminders() {
        availableReminderLists = eventStore.calendars(for: .reminder)
            .map { ReminderListInfo(id: $0.calendarIdentifier, title: $0.title) }
            .sorted { $0.title.localizedCompare($1.title) == .orderedAscending }

        remindersFetchGeneration += 1
        let generation = remindersFetchGeneration

        let now = Date()
        let past = Calendar.current.date(byAdding: .day, value: -30, to: now)
        let incomplete = eventStore.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        let completed = eventStore.predicateForCompletedReminders(withCompletionDateStarting: past, ending: now.addingTimeInterval(60), calendars: nil)

        let group = DispatchGroup()
        let lock = DispatchQueue(label: "CalendarTodo.reminders.fetch")
        var fetched: [EKReminder] = []

        group.enter()
        eventStore.fetchReminders(matching: incomplete) { reminders in
            lock.sync { fetched.append(contentsOf: reminders ?? []) }
            group.leave()
        }

        group.enter()
        eventStore.fetchReminders(matching: completed) { reminders in
            lock.sync { fetched.append(contentsOf: reminders ?? []) }
            group.leave()
        }

        group.notify(queue: .main) { [weak self] in
            guard let self, self.remindersFetchGeneration == generation else { return }
            let existingIDByReminder = self.todos.reduce(into: [String: UUID]()) { dict, todo in
                if let rid = todo.reminderIdentifier {
                    dict[rid] = todo.id
                }
            }
            let remoteItems = fetched
                .reduce(into: [String: TodoItem]()) { result, reminder in
                    let rid = reminder.calendarItemIdentifier
                    result[rid] = self.todoItem(from: reminder, existingID: existingIDByReminder[rid])
                }
                .values
            let localOnly = self.todos.filter { $0.reminderIdentifier == nil }
            self.todos = (localOnly + Array(remoteItems)).sorted { $0.date < $1.date }
            self.remindersAccess = .granted
            self.lastRemindersRefresh = Date()
            self.save()
        }
    }

    // MARK: - Todos

    func todos(on date: Date) -> [TodoItem] {
        let dayStart = Calendar.current.startOfDay(for: date)
        return ensureTodosByDay()[dayStart] ?? []
    }

    func todosToday() -> [TodoItem] {
        todos(on: Date())
    }

    func todosPending() -> [TodoItem] {
        if let cached = cachedTodosPending { return cached }
        let res = todos.filter { !$0.isCompleted }.sorted { $0.date < $1.date }
        cachedTodosPending = res
        return res
    }

    func todosCompleted() -> [TodoItem] {
        if let cached = cachedTodosCompleted { return cached }
        let res = todos.filter { $0.isCompleted }.sorted { $0.date > $1.date }
        cachedTodosCompleted = res
        return res
    }

    func todosUpcoming(days: Int = 7) -> [TodoItem] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!
        let end = cal.date(byAdding: .day, value: days + 1, to: todayStart)!
        return todos.filter { !$0.isCompleted && $0.date >= tomorrowStart && $0.date < end }
            .sorted { $0.date < $1.date }
    }

    func todosOverdue() -> [TodoItem] {
        let todayKey = CachedFormatters.dayKey(Date())
        if let cached = cachedTodosOverdue, cachedOverdueDayKey == todayKey {
            return cached
        }
        let todayStart = Calendar.current.startOfDay(for: Date())
        let res = todos.filter { !$0.isCompleted && $0.date < todayStart }
            .sorted { $0.date < $1.date }
        cachedTodosOverdue = res
        cachedOverdueDayKey = todayKey
        return res
    }

    var todoCounts: (pending: Int, completed: Int, overdue: Int) {
        let todayStart = Calendar.current.startOfDay(for: Date())
        var p = 0, c = 0, o = 0
        for item in todos {
            if item.isCompleted {
                c += 1
            } else {
                p += 1
                if item.date < todayStart { o += 1 }
            }
        }
        return (p, c, o)
    }

    func addTodo(
        title: String,
        notes: String = "",
        date: Date = Date(),
        priority: Priority = .none,
        listIdentifier: String? = nil,
        recurrence: RecurrenceRuleOption = .none
    ) {
        let listTitle = listIdentifier.flatMap { id in availableReminderLists.first(where: { $0.id == id })?.title }
        var item = TodoItem(
            title: title,
            notes: notes,
            date: date,
            priority: priority,
            listIdentifier: listIdentifier,
            listTitle: listTitle,
            recurrence: recurrence
        )
        if remindersAccessIsGranted, let reminder = makeReminder(title: title, notes: notes, date: date, priority: priority, listIdentifier: listIdentifier, recurrence: recurrence) {
            item.reminderIdentifier = reminder.calendarItemIdentifier
            item.listIdentifier = reminder.calendar?.calendarIdentifier
            item.listTitle = reminder.calendar?.title
        }
        todos.append(item)
        save()
    }

    @discardableResult
    func postponeOverdueTodos(dayOffset: Int, hour: Int = 18) -> Int {
        let cal = Calendar.current
        let baseDay = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: Date())) ?? Date()
        var comps = cal.dateComponents([.year, .month, .day], from: baseDay)
        comps.hour = hour
        comps.minute = 0
        let targetDate = cal.date(from: comps) ?? baseDay

        let overdueIDs = Set(todosOverdue().map(\.id))
        guard !overdueIDs.isEmpty else { return 0 }

        var previousDates: [(id: UUID, date: Date)] = []
        var count = 0
        var batchedReminderSave = false
        for i in todos.indices where overdueIDs.contains(todos[i].id) {
            previousDates.append((todos[i].id, todos[i].date))
            todos[i].date = targetDate
            if let reminder = reminder(for: todos[i]) {
                apply(
                    title: todos[i].title,
                    notes: todos[i].notes,
                    date: targetDate,
                    priority: todos[i].priority,
                    completed: todos[i].isCompleted,
                    recurrence: todos[i].recurrence,
                    to: reminder
                )
                do {
                    try eventStore.save(reminder, commit: false)
                    batchedReminderSave = true
                } catch {
                    remindersAccess = .failed("提醒事项保存失败：\(error.localizedDescription)")
                }
            }
            count += 1
        }
        if batchedReminderSave {
            do {
                try eventStore.commit()
            } catch {
                remindersAccess = .failed("提醒事项保存失败：\(error.localizedDescription)")
            }
        }
        save()
        let label = dayOffset == 0 ? "已顺延 \(count) 项逾期至今天" : "已顺延 \(count) 项逾期至明天"
        recordBatchUndo(summary: label, previousDates: previousDates)
        return count
    }

    /// 晚间一键收尾：把今日未完成待办统一平滑移至明早指定整点（默认 09:00）。
    @discardableResult
    func postponeTodayRemainingTodos(hour: Int = 9) -> Int {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) ?? Date()
        var comps = cal.dateComponents([.year, .month, .day], from: tomorrow)
        comps.hour = hour
        comps.minute = 0
        let targetDate = cal.date(from: comps) ?? tomorrow

        let remainingIDs = Set(todosToday().filter { !$0.isCompleted }.map(\.id))
        guard !remainingIDs.isEmpty else { return 0 }

        var previousDates: [(id: UUID, date: Date)] = []
        var count = 0
        var batchedReminderSave = false
        for i in todos.indices where remainingIDs.contains(todos[i].id) {
            previousDates.append((todos[i].id, todos[i].date))
            todos[i].date = targetDate
            if let reminder = reminder(for: todos[i]) {
                apply(
                    title: todos[i].title,
                    notes: todos[i].notes,
                    date: targetDate,
                    priority: todos[i].priority,
                    completed: todos[i].isCompleted,
                    recurrence: todos[i].recurrence,
                    to: reminder
                )
                do {
                    try eventStore.save(reminder, commit: false)
                    batchedReminderSave = true
                } catch {
                    remindersAccess = .failed("提醒事项保存失败：\(error.localizedDescription)")
                }
            }
            count += 1
        }
        if batchedReminderSave {
            do {
                try eventStore.commit()
            } catch {
                remindersAccess = .failed("提醒事项保存失败：\(error.localizedDescription)")
            }
        }
        save()
        recordBatchUndo(summary: "已将 \(count) 项余项移至明早 \(hour):00", previousDates: previousDates)
        return count
    }

    private func recordBatchUndo(summary: String, previousDates: [(id: UUID, date: Date)]) {
        guard !previousDates.isEmpty else { return }
        lastBatchUndo = TodoBatchUndoSnapshot(summary: summary, previousDates: previousDates)
        batchUndoClearWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.lastBatchUndo = nil
        }
        batchUndoClearWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0, execute: work)
    }

    @discardableResult
    func undoLastBatchReschedule() -> Int {
        guard let snap = lastBatchUndo else { return 0 }
        batchUndoClearWork?.cancel()
        batchUndoClearWork = nil
        lastBatchUndo = nil
        let map = Dictionary(uniqueKeysWithValues: snap.previousDates.map { ($0.id, $0.date) })
        var restored = 0
        var batchedReminderSave = false
        for i in todos.indices {
            guard let oldDate = map[todos[i].id] else { continue }
            todos[i].date = oldDate
            if let reminder = reminder(for: todos[i]) {
                apply(
                    title: todos[i].title,
                    notes: todos[i].notes,
                    date: oldDate,
                    priority: todos[i].priority,
                    completed: todos[i].isCompleted,
                    recurrence: todos[i].recurrence,
                    to: reminder
                )
                if (try? eventStore.save(reminder, commit: false)) != nil {
                    batchedReminderSave = true
                }
            }
            restored += 1
        }
        if batchedReminderSave {
            try? eventStore.commit()
        }
        save()
        return restored
    }

    @discardableResult
    func scheduleTimeBlock(for item: TodoItem, start: Date, durationMinutes: Int = 30) -> Bool {
        let end = start.addingTimeInterval(TimeInterval(max(15, durationMinutes) * 60))
        return addCalendarEvent(
            title: item.title,
            startDate: start,
            endDate: end,
            location: "",
            notes: item.notes.isEmpty ? "由 CalendarTodo 时间块创建" : item.notes,
            isAllDay: false
        )
    }

    @discardableResult
    func addCalendarEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        location: String = "",
        notes: String = "",
        isAllDay: Bool = false
    ) -> Bool {
        guard case .granted = calendarAccess,
              let targetCalendar = eventStore.defaultCalendarForNewEvents else {
            return false
        }
        let event = EKEvent(eventStore: eventStore)
        event.calendar = targetCalendar
        event.title = title
        event.location = location.isEmpty ? nil : location
        event.notes = notes.isEmpty ? nil : notes
        event.isAllDay = isAllDay
        event.startDate = startDate
        event.endDate = isAllDay ? startDate : max(endDate, startDate.addingTimeInterval(900))
        do {
            try eventStore.save(event, span: .thisEvent, commit: true)
            lastSyncError = nil
            fetchEvents()
            return true
        } catch {
            lastSyncError = "写入日历失败：\(error.localizedDescription)"
            return false
        }
    }

    private func findEKEvent(for event: CalendarEvent) -> EKEvent? {
        let searchStart = event.startDate.addingTimeInterval(-60)
        let searchEnd = event.endDate.addingTimeInterval(60)
        let pred = eventStore.predicateForEvents(withStart: searchStart, end: searchEnd, calendars: nil)
        if let exact = eventStore.events(matching: pred).first(where: {
            $0.eventIdentifier == event.eventIdentifier && abs($0.startDate.timeIntervalSince(event.startDate)) < 2
        }) {
            return exact
        }
        return eventStore.event(withIdentifier: event.eventIdentifier)
    }

    @discardableResult
    func updateCalendarEvent(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        location: String,
        notes: String,
        isAllDay: Bool
    ) -> Bool {
        let existingIdx = calendarEvents.firstIndex(where: { $0.id == id || $0.eventIdentifier == id })
        let existing = existingIdx.map { calendarEvents[$0] }
        let safeEnd = isAllDay ? startDate : max(endDate, startDate.addingTimeInterval(900))

        if case .granted = calendarAccess,
           let ekEvent = existing.flatMap({ findEKEvent(for: $0) }) ?? eventStore.event(withIdentifier: id) {
            ekEvent.title = title
            ekEvent.location = location.isEmpty ? nil : location
            ekEvent.notes = notes.isEmpty ? nil : notes
            ekEvent.isAllDay = isAllDay
            ekEvent.startDate = startDate
            ekEvent.endDate = safeEnd
            do {
                try eventStore.save(ekEvent, span: .thisEvent, commit: true)
                lastSyncError = nil
                fetchEvents()
                return true
            } catch {
                lastSyncError = "更新日程失败：\(error.localizedDescription)"
                return false
            }
        }

        // Non-EventKit / unit-test in-memory fallback
        if let idx = existingIdx, let old = existing {
            calendarEvents[idx] = CalendarEvent(
                id: old.id,
                eventIdentifier: old.eventIdentifier,
                title: title,
                startDate: startDate,
                endDate: safeEnd,
                isAllDay: isAllDay,
                calendar: old.calendar,
                calendarIdentifier: old.calendarIdentifier,
                color: old.color,
                location: location,
                notes: notes,
                url: old.url
            )
            calendarEvents.sort { $0.startDate < $1.startDate }
            syncWidgetSnapshot()
            return true
        }
        return false
    }

    @discardableResult
    func rescheduleCalendarEvent(id: String, newStart: Date) -> Bool {
        guard let existing = calendarEvents.first(where: { $0.id == id || $0.eventIdentifier == id }) else { return false }
        let duration = max(900, existing.endDate.timeIntervalSince(existing.startDate))
        return updateCalendarEvent(
            id: existing.id,
            title: existing.title,
            startDate: newStart,
            endDate: newStart.addingTimeInterval(duration),
            location: existing.location,
            notes: existing.notes,
            isAllDay: existing.isAllDay
        )
    }

    @discardableResult
    func deleteCalendarEvent(id: String) -> Bool {
        let existing = calendarEvents.first(where: { $0.id == id || $0.eventIdentifier == id })
        if case .granted = calendarAccess,
           let ekEvent = existing.flatMap({ findEKEvent(for: $0) }) ?? eventStore.event(withIdentifier: id) {
            do {
                try eventStore.remove(ekEvent, span: .thisEvent, commit: true)
                lastSyncError = nil
                fetchEvents()
                return true
            } catch {
                lastSyncError = "删除日程失败：\(error.localizedDescription)"
                return false
            }
        }
        guard existing != nil else { return false }
        calendarEvents.removeAll { $0.id == id || $0.eventIdentifier == id }
        syncWidgetSnapshot()
        return true
    }

    func updateTodo(
        _ item: TodoItem,
        title: String,
        notes: String,
        date: Date,
        priority: Priority,
        listIdentifier: String? = nil,
        recurrence: RecurrenceRuleOption = .none
    ) {
        guard let i = todos.firstIndex(where: { $0.id == item.id }) else { return }
        todos[i].title = title
        todos[i].notes = notes
        todos[i].date = date
        todos[i].priority = priority
        todos[i].recurrence = recurrence
        if let listIdentifier {
            todos[i].listIdentifier = listIdentifier
            todos[i].listTitle = availableReminderLists.first(where: { $0.id == listIdentifier })?.title ?? todos[i].listTitle
        }
        if remindersAccessIsGranted {
            if let reminder = reminder(for: todos[i]) {
                if let listIdentifier, let cal = eventStore.calendar(withIdentifier: listIdentifier) {
                    reminder.calendar = cal
                }
                apply(title: title, notes: notes, date: date, priority: priority, completed: todos[i].isCompleted, recurrence: recurrence, to: reminder)
                save(reminder: reminder)
            } else if let reminder = makeReminder(title: title, notes: notes, date: date, priority: priority, listIdentifier: todos[i].listIdentifier, recurrence: recurrence) {
                todos[i].reminderIdentifier = reminder.calendarItemIdentifier
                todos[i].listIdentifier = reminder.calendar?.calendarIdentifier
                todos[i].listTitle = reminder.calendar?.title
            }
        }
        save()
    }

    func toggleComplete(_ item: TodoItem) {
        if let i = todos.firstIndex(where: { $0.id == item.id }) {
            todos[i].isCompleted.toggle()
            if let reminder = reminder(for: todos[i]) {
                reminder.isCompleted = todos[i].isCompleted
                save(reminder: reminder)
            }
            save()
        }
    }

    func delete(_ item: TodoItem) {
        if let reminder = reminder(for: item) {
            try? eventStore.remove(reminder, commit: true)
        }
        todos.removeAll { $0.id == item.id }
        save()
    }

    private var remindersAccessIsGranted: Bool {
        if case .granted = remindersAccess { return true }
        return false
    }

    private func todoItem(from reminder: EKReminder, existingID: UUID? = nil) -> TodoItem {
        let rawTitle = reminder.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return TodoItem(id: existingID ?? UUID(),
                        title: rawTitle.isEmpty ? "(无标题)" : rawTitle,
                        notes: reminder.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                        date: reminderDate(reminder),
                        priority: priority(from: reminder.priority),
                        isCompleted: reminder.isCompleted,
                        createdAt: reminder.creationDate ?? Date(),
                        reminderIdentifier: reminder.calendarItemIdentifier,
                        listIdentifier: reminder.calendar?.calendarIdentifier,
                        listTitle: reminder.calendar?.title,
                        recurrence: recurrenceOption(from: reminder.recurrenceRules?.first))
    }

    private func reminderDate(_ reminder: EKReminder) -> Date {
        let cal = Calendar.current
        if let due = reminder.dueDateComponents, let d = due.date ?? cal.date(from: due) {
            return d
        }
        if let start = reminder.startDateComponents, let d = start.date ?? cal.date(from: start) {
            return d
        }
        return reminder.creationDate ?? Date()
    }

    private func makeReminder(title: String, notes: String, date: Date, priority: Priority, listIdentifier: String? = nil, recurrence: RecurrenceRuleOption = .none) -> EKReminder? {
        let targetCalendar = listIdentifier.flatMap { eventStore.calendar(withIdentifier: $0) }
            ?? eventStore.defaultCalendarForNewReminders()
        guard let calendar = targetCalendar else { return nil }
        let reminder = EKReminder(eventStore: eventStore)
        reminder.calendar = calendar
        apply(title: title, notes: notes, date: date, priority: priority, completed: false, recurrence: recurrence, to: reminder)
        return save(reminder: reminder) ? reminder : nil
    }

    private func reminder(for item: TodoItem) -> EKReminder? {
        guard let identifier = item.reminderIdentifier else { return nil }
        return eventStore.calendarItem(withIdentifier: identifier) as? EKReminder
    }

    private func apply(title: String, notes: String, date: Date, priority: Priority, completed: Bool, recurrence: RecurrenceRuleOption = .none, to reminder: EKReminder) {
        reminder.title = title
        reminder.notes = notes.isEmpty ? nil : notes
        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.calendar = Calendar.current
        comps.timeZone = TimeZone.current
        reminder.dueDateComponents = comps
        reminder.priority = reminderPriority(from: priority)
        reminder.isCompleted = completed
        reminder.recurrenceRules = ekRecurrenceRule(from: recurrence).map { [$0] }
    }

    private func ekRecurrenceRule(from option: RecurrenceRuleOption) -> EKRecurrenceRule? {
        switch option {
        case .none: return nil
        case .daily:
            return EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil)
        case .weekdays:
            let days = [EKRecurrenceDayOfWeek(.monday), EKRecurrenceDayOfWeek(.tuesday), EKRecurrenceDayOfWeek(.wednesday), EKRecurrenceDayOfWeek(.thursday), EKRecurrenceDayOfWeek(.friday)]
            return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, daysOfTheWeek: days, daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: nil)
        case .weekly:
            return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
        case .monthly:
            return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, end: nil)
        }
    }

    private func recurrenceOption(from rule: EKRecurrenceRule?) -> RecurrenceRuleOption {
        guard let rule else { return .none }
        switch rule.frequency {
        case .daily: return .daily
        case .weekly:
            if let days = rule.daysOfTheWeek, days.count == 5 { return .weekdays }
            return .weekly
        case .monthly: return .monthly
        default: return .none
        }
    }

    @discardableResult
    private func save(reminder: EKReminder) -> Bool {
        do {
            try eventStore.save(reminder, commit: true)
            return true
        } catch {
            remindersAccess = .failed("提醒事项保存失败：\(error.localizedDescription)")
            return false
        }
    }

    private func priority(from value: Int) -> Priority {
        switch value {
        case 1...4: return .high
        case 5: return .medium
        case 6...9: return .low
        default: return .none
        }
    }

    private func reminderPriority(from priority: Priority) -> Int {
        switch priority {
        case .high: return 1
        case .medium: return 5
        case .low: return 9
        case .none: return 0
        }
    }

    // MARK: - Persistence

    private func save() {
        if let d = try? JSONEncoder().encode(todos) {
            userDefaults.set(d, forKey: todosKey)
        }
        syncWidgetSnapshot()
    }

    func buildWidgetSnapshot(now: Date = Date()) -> CalendarTodoWidgetSnapshot {
        let todayEvents = eventsToday().prefix(6).map {
            WidgetEventItem(id: $0.id, title: $0.title, startDate: $0.startDate, endDate: $0.endDate, isAllDay: $0.isAllDay, calendar: $0.calendar)
        }
        let todayTodos = todosToday()
        let widgetTodos = todayTodos.prefix(8).map {
            WidgetTodoItem(id: $0.id, title: $0.title, date: $0.date, priorityRaw: $0.priority.rawValue, isCompleted: $0.isCompleted)
        }
        return CalendarTodoWidgetSnapshot(
            updatedAt: now,
            events: Array(todayEvents),
            todos: Array(widgetTodos),
            completedToday: todayTodos.filter(\.isCompleted).count,
            totalToday: todayTodos.count,
            overdueCount: todosOverdue().count,
            lunarLabel: ChineseCalendarHelper.widgetLunarLabel(for: now),
            festivalCountdown: CountdownEvent.nextCountdownLabel(from: now)
                ?? ChineseCalendarHelper.nextFestivalCountdown(from: now)
        )
    }

    private func syncWidgetSnapshot() {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        widgetSyncWorkItem?.cancel()
        let snapshot = buildWidgetSnapshot()
        let work = DispatchWorkItem {
            Self.widgetSyncQueue.async {
                snapshot.save()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        widgetSyncWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func load() {
        if let d = userDefaults.data(forKey: todosKey),
           let items = try? JSONDecoder().decode([TodoItem].self, from: d) {
            todos = items
        }
    }
}
