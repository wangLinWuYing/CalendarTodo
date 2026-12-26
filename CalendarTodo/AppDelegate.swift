import AppKit
import Combine

class AppDelegate: NSObject, NSApplicationDelegate {
    var vm: AppViewModel?
    var settings: AppSettings?
    var focusTimer: FocusTimerManager?
    var panelController: EdgePanelController?
    var meetingAlertController: MeetingAlertController?
    var statusItem: NSStatusItem?
    private let hotKeyManager = HotKeyManager()
    private var cancellables: Set<AnyCancellable> = []
    private var statusBarTimer: Timer?
    private var pendingURLs: [URL] = []

    private lazy var statusMenu: NSMenu = {
        let menu = NSMenu()
        let toggleItem = NSMenuItem(title: "打开面板", action: #selector(showPanel), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let settingsItem = NSMenuItem(title: "偏好设置…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        return menu
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        NSApp.setActivationPolicy(.accessory)

        let appSettings = AppSettings()
        let viewModel = AppViewModel(settings: appSettings)
        let timerManager = FocusTimerManager()
        self.vm = viewModel
        self.settings = appSettings
        self.focusTimer = timerManager

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem?.button {
            btn.image = NSImage(systemSymbolName: "calendar.badge.clock", accessibilityDescription: "CalendarTodo")
            btn.image?.isTemplate = true
            btn.imagePosition = .imageLeading
            btn.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            btn.toolTip = "CalendarTodo"
            btn.target = self
            btn.action = #selector(statusItemClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        panelController = EdgePanelController(vm: viewModel, settings: appSettings, focusTimer: timerManager)
        panelController?.setStatusAnchorButton(statusItem?.button)
        meetingAlertController = MeetingAlertController(vm: viewModel, settings: appSettings)
        bindMenuBarAndHotKey(vm: viewModel, settings: appSettings, focusTimer: timerManager)

        let queued = pendingURLs
        pendingURLs.removeAll()
        if queued.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                NSApp.activate(ignoringOtherApps: true)
                self?.panelController?.showFromLaunch()
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                NSApp.activate(ignoringOtherApps: true)
                for url in queued {
                    self?.handleURLCommand(url)
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusBarTimer?.invalidate()
        hotKeyManager.unregister()
        focusTimer?.stop()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        panelController?.showFromLaunch()
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard panelController != nil else {
            pendingURLs.append(contentsOf: urls)
            return
        }
        for url in urls {
            handleURLCommand(url)
        }
    }

    private func handleURLCommand(_ url: URL) {
        guard let command = URLCommand.parse(url) else { return }
        switch command {
        case .openTab(let tab):
            panelController?.showFromLaunch()
            NotificationCenter.default.post(name: .calendarTodoSelectTab, object: tab)
        case .openSettings:
            panelController?.showAndOpenSettings()
        case .openInsights:
            panelController?.showFromLaunch()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                NotificationCenter.default.post(name: .calendarTodoOpenInsights, object: nil)
            }
        case .addTodo(let rawText):
            let parsed = NaturalLanguageTodoParser.parse(rawText)
            vm?.addTodo(
                title: parsed.title,
                date: parsed.date ?? Date(),
                priority: parsed.priority ?? .none,
                recurrence: parsed.recurrence ?? .none
            )
            panelController?.showFromLaunch()
            NotificationCenter.default.post(name: .calendarTodoSelectTab, object: AppTab.todos)
        case .toggleTodo(let id):
            if let item = vm?.todos.first(where: { $0.id == id }) {
                vm?.toggleComplete(item)
            }
        case .startFocus(let id, let minutes):
            if let item = vm?.todos.first(where: { $0.id == id }) {
                focusTimer?.start(todo: item, durationMinutes: minutes)
                panelController?.showFromLaunch()
            }
        }
    }

    private func bindMenuBarAndHotKey(vm: AppViewModel, settings: AppSettings, focusTimer: FocusTimerManager) {
        Publishers.CombineLatest4(vm.$calendarEvents, vm.$todos, settings.$menuBarDisplayMode, settings.$hiddenCalendarIDs)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, todos, mode, _ in
                self?.updateStatusBarTitle(events: vm.visibleCalendarEvents, todos: todos, mode: mode)
            }
            .store(in: &cancellables)

        Publishers.CombineLatest3(focusTimer.$activeTodo, focusTimer.tickState.$remainingSeconds, focusTimer.$didCompleteSession)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _ in
                guard let self else { return }
                if let button = self.statusItem?.button, let focusTitle = self.focusTimer?.menuBarTitle {
                    button.title = focusTitle
                    return
                }
                guard let vm = self.vm, let settings = self.settings else { return }
                self.updateStatusBarTitle(events: vm.visibleCalendarEvents, todos: vm.todos, mode: settings.menuBarDisplayMode)
            }
            .store(in: &cancellables)

        settings.$hotKeyPreset
            .receive(on: DispatchQueue.main)
            .sink { [weak self] preset in
                self?.hotKeyManager.register(preset: preset) { [weak self] in
                    self?.panelController?.toggleFromTrigger()
                }
            }
            .store(in: &cancellables)

        let barTimer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            guard let self, let vm = self.vm, let settings = self.settings else { return }
            self.updateStatusBarTitle(events: vm.visibleCalendarEvents, todos: vm.todos, mode: settings.menuBarDisplayMode)
        }
        barTimer.tolerance = 2.0
        RunLoop.main.add(barTimer, forMode: .common)
        statusBarTimer = barTimer
    }

    private func updateStatusBarTitle(events: [CalendarEvent], todos: [TodoItem], mode: MenuBarDisplayMode) {
        guard let button = statusItem?.button else { return }
        if let focusTitle = focusTimer?.menuBarTitle {
            button.title = focusTitle
            return
        }
        button.title = MenuBarSummaryFormatter.title(mode: mode, events: events, todos: todos)
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard NSApp.currentEvent?.type != .rightMouseUp else {
            statusMenu.popUp(positioning: nil,
                             at: NSPoint(x: 0, y: sender.bounds.height + 4),
                             in: sender)
            return
        }
        togglePanel()
    }

    @objc private func showPanel() {
        panelController?.showFromLaunch()
    }

    @objc private func openSettings() {
        panelController?.showAndOpenSettings()
    }

    @objc private func togglePanel() {
        panelController?.toggleFromTrigger()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
