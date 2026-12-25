import Foundation
import EventKit
import AppKit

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

class AppViewModel: ObservableObject {
    @Published var todos: [TodoItem] = []
    @Published var calendarEvents: [CalendarEvent] = []
    @Published var calendarAccess: CalendarAccessState = .unknown
    @Published var remindersAccess: CalendarAccessState = .unknown
    @Published var lastCalendarRefresh: Date?
    @Published var lastRemindersRefresh: Date?
    @Published var dayTick: Date = Date()

    private let todosKey = "todos_data"
    private let userDefaults: UserDefaults
    private let eventStore = EKEventStore()
    private var storeObserver: NSObjectProtocol?
    private var dayChangeObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var refreshDebounceWorkItem: DispatchWorkItem?
    private var midnightTimer: Timer?

    init(userDefaults: UserDefaults = .standard, autoSync: Bool = true) {
        self.userDefaults = userDefaults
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
        dayTick = Date()
        refreshCalendar()
        refreshReminders()
    }

    func fetchEvents() {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 30, to: start)!
        let pred = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        calendarEvents = eventStore.events(matching: pred).map {
            CalendarEvent(id: $0.eventIdentifier ?? UUID().uuidString,
                          title: $0.title ?? "(无标题)",
                          startDate: $0.startDate, endDate: $0.endDate,
                          isAllDay: $0.isAllDay,
                          calendar: $0.calendar?.title ?? "",
                          color: $0.calendar?.cgColor)
        }.sorted { $0.startDate < $1.startDate }
        calendarAccess = .granted
        lastCalendarRefresh = Date()
    }

    func eventsToday() -> [CalendarEvent] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!
        return calendarEvents.filter { event in
            cal.isDateInToday(event.startDate) || (event.startDate < tomorrowStart && event.endDate > todayStart)
        }
    }

    func eventsUpcoming() -> [CalendarEvent] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!
        let weekEnd = cal.date(byAdding: .day, value: 8, to: todayStart)!
        return calendarEvents.filter { $0.startDate >= tomorrowStart && $0.startDate < weekEnd }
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
        let now = Date()
        let past = Calendar.current.date(byAdding: .day, value: -30, to: now)
        let future = Calendar.current.date(byAdding: .day, value: 60, to: now)
        let incomplete = eventStore.predicateForIncompleteReminders(withDueDateStarting: nil, ending: future, calendars: nil)
        let completed = eventStore.predicateForCompletedReminders(withCompletionDateStarting: past, ending: now, calendars: nil)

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
            guard let self else { return }
            let remoteItems = fetched
                .reduce(into: [String: TodoItem]()) { result, reminder in
                    result[reminder.calendarItemIdentifier] = self.todoItem(from: reminder)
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

    func todosToday() -> [TodoItem] {
        todos.filter { Calendar.current.isDateInToday($0.date) }
            .sorted { $0.priority.rawValue > $1.priority.rawValue }
    }

    func todosPending() -> [TodoItem] {
        todos.filter { !$0.isCompleted }.sorted { $0.date < $1.date }
    }

    func todosCompleted() -> [TodoItem] {
        todos.filter { $0.isCompleted }.sorted { $0.date > $1.date }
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
        todos.filter { !$0.isCompleted && $0.date < Date() && !Calendar.current.isDateInToday($0.date) }
            .sorted { $0.date < $1.date }
    }

    func addTodo(title: String, notes: String = "", date: Date = Date(), priority: Priority = .none) {
        var item = TodoItem(title: title, notes: notes, date: date, priority: priority)
        if remindersAccessIsGranted, let reminder = makeReminder(title: title, notes: notes, date: date, priority: priority) {
            item.reminderIdentifier = reminder.calendarItemIdentifier
        }
        todos.append(item)
        save()
    }

    func updateTodo(_ item: TodoItem, title: String, notes: String, date: Date, priority: Priority) {
        guard let i = todos.firstIndex(where: { $0.id == item.id }) else { return }
        todos[i].title = title
        todos[i].notes = notes
        todos[i].date = date
        todos[i].priority = priority
        if remindersAccessIsGranted {
            if let reminder = reminder(for: todos[i]) {
                apply(title: title, notes: notes, date: date, priority: priority, completed: todos[i].isCompleted, to: reminder)
                save(reminder: reminder)
            } else if let reminder = makeReminder(title: title, notes: notes, date: date, priority: priority) {
                todos[i].reminderIdentifier = reminder.calendarItemIdentifier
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

    private func todoItem(from reminder: EKReminder) -> TodoItem {
        let rawTitle = reminder.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return TodoItem(title: rawTitle.isEmpty ? "(无标题)" : rawTitle,
                        notes: reminder.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                        date: reminderDate(reminder),
                        priority: priority(from: reminder.priority),
                        isCompleted: reminder.isCompleted,
                        createdAt: reminder.creationDate ?? Date(),
                        reminderIdentifier: reminder.calendarItemIdentifier)
    }

    private func reminderDate(_ reminder: EKReminder) -> Date {
        reminder.dueDateComponents?.date
            ?? reminder.startDateComponents?.date
            ?? reminder.creationDate
            ?? Date()
    }

    private func makeReminder(title: String, notes: String, date: Date, priority: Priority) -> EKReminder? {
        guard let calendar = eventStore.defaultCalendarForNewReminders() else { return nil }
        let reminder = EKReminder(eventStore: eventStore)
        reminder.calendar = calendar
        apply(title: title, notes: notes, date: date, priority: priority, completed: false, to: reminder)
        return save(reminder: reminder) ? reminder : nil
    }

    private func reminder(for item: TodoItem) -> EKReminder? {
        guard let identifier = item.reminderIdentifier else { return nil }
        return eventStore.calendarItem(withIdentifier: identifier) as? EKReminder
    }

    private func apply(title: String, notes: String, date: Date, priority: Priority, completed: Bool, to reminder: EKReminder) {
        reminder.title = title
        reminder.notes = notes.isEmpty ? nil : notes
        reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        reminder.priority = reminderPriority(from: priority)
        reminder.isCompleted = completed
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
    }

    private func load() {
        if let d = userDefaults.data(forKey: todosKey),
           let items = try? JSONDecoder().decode([TodoItem].self, from: d) {
            todos = items
        }
    }
}
