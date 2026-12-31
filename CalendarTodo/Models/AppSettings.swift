import Foundation
import SwiftUI
import ServiceManagement
import Carbon.HIToolbox

struct CountdownEvent: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var targetDate: Date

    static let defaultsKey = "calendarTodo.customCountdowns"

    static func load(from defaults: UserDefaults = .standard) -> [CountdownEvent] {
        guard let data = defaults.data(forKey: defaultsKey),
              let list = try? JSONDecoder().decode([CountdownEvent].self, from: data) else {
            return []
        }
        return list.sorted { $0.targetDate < $1.targetDate }
    }

    static func save(_ list: [CountdownEvent], to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: defaultsKey)
        }
    }

    static func nextCountdownLabel(
        from date: Date = Date(),
        events: [CountdownEvent]? = nil,
        calendar: Calendar = .current
    ) -> String? {
        let list = events ?? load()
        let today = calendar.startOfDay(for: date)
        let upcoming = list
            .map { ev -> (String, Int) in
                let target = calendar.startOfDay(for: ev.targetDate)
                let days = calendar.dateComponents([.day], from: today, to: target).day ?? -1
                return (ev.title.trimmingCharacters(in: .whitespacesAndNewlines), days)
            }
            .filter { !$0.0.isEmpty && $0.1 >= 0 && $0.1 <= 365 }
            .sorted { $0.1 < $1.1 }
        guard let first = upcoming.first else { return nil }
        return first.1 == 0 ? "今日 · \(first.0)" : "距\(first.0) \(first.1) 天"
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var next: AppearanceMode {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
        }
    }
}

enum PanelEdge: String, CaseIterable, Identifiable {
    case right
    case left

    var id: String { rawValue }

    var label: String {
        switch self {
        case .right: return "屏幕右侧"
        case .left: return "屏幕左侧"
        }
    }
}

enum WindowPresentationStyle: String, CaseIterable, Identifiable {
    case edgeSidebar
    case menuBarPopover

    var id: String { rawValue }

    var label: String {
        switch self {
        case .edgeSidebar: return "边缘侧边栏"
        case .menuBarPopover: return "菜单栏下拉"
        }
    }
}

enum MenuBarDisplayMode: String, CaseIterable, Identifiable {
    case iconOnly
    case nextEvent
    case todoCount

    var id: String { rawValue }

    var label: String {
        switch self {
        case .iconOnly: return "仅图标"
        case .nextEvent: return "下一个日程"
        case .todoCount: return "今日待办数"
        }
    }
}

enum HotKeyPreset: String, CaseIterable, Identifiable {
    case optionSpace
    case commandShiftC
    case optionC
    case disabled

    var id: String { rawValue }

    var label: String {
        switch self {
        case .optionSpace: return "⌥ Space"
        case .commandShiftC: return "⌘ ⇧ C"
        case .optionC: return "⌥ C"
        case .disabled: return "关闭"
        }
    }

    var carbonSpec: (keyCode: UInt32, modifiers: UInt32)? {
        switch self {
        case .optionSpace:
            return (UInt32(kVK_Space), UInt32(optionKey))
        case .commandShiftC:
            return (UInt32(kVK_ANSI_C), UInt32(cmdKey | shiftKey))
        case .optionC:
            return (UInt32(kVK_ANSI_C), UInt32(optionKey))
        case .disabled:
            return nil
        }
    }
}

final class AppSettings: ObservableObject {
    private enum Keys {
        static let appearance = "settings.appearanceMode"
        static let panelEdge = "settings.panelEdge"
        static let edgeTriggerEnabled = "settings.edgeTriggerEnabled"
        static let pauseEdgeInFullscreen = "settings.pauseEdgeInFullscreen"
        static let edgeHoverDelayMs = "settings.edgeHoverDelayMs"
        static let menuBarDisplayMode = "settings.menuBarDisplayMode"
        static let hotKeyPreset = "settings.hotKeyPreset"
        static let hiddenCalendarIDs = "settings.hiddenCalendarIDs"
        static let meetingAlertEnabled = "settings.meetingAlertEnabled"
        static let meetingAlertLeadMinutes = "settings.meetingAlertLeadMinutes"
        static let meetingAlertOnlyWithLink = "settings.meetingAlertOnlyWithLink"
        static let customMeetingDomains = "settings.customMeetingDomains"
        static let defaultFocusMinutes = "settings.defaultFocusMinutes"
        static let language = "settings.language"
        static let worldClockEnabled = "settings.worldClockEnabled"
        static let worldClockTimeZoneIDs = "settings.worldClockTimeZoneIDs"
        static let windowStyle = "settings.windowStyle"
        static let markWriteExportFolder = "settings.markWriteExportFolder"
        static let syncSuiteAppearance = "settings.syncSuiteAppearance"
        static let showChineseCalendar = "settings.showChineseCalendar"
        static let ambientSoundProfile = "settings.ambientSoundProfile"
    }

    private let defaults: UserDefaults
    private var isApplyingRemoteAppearance = false
    private var appearanceObserver: NSObjectProtocol?

    @Published var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: Keys.appearance)
            if !isApplyingRemoteAppearance && syncSuiteAppearance {
                SuiteBridge.postAppearanceChanged(mode: appearanceMode.rawValue)
            }
        }
    }
    @Published var panelEdge: PanelEdge {
        didSet { defaults.set(panelEdge.rawValue, forKey: Keys.panelEdge) }
    }
    @Published var edgeTriggerEnabled: Bool {
        didSet { defaults.set(edgeTriggerEnabled, forKey: Keys.edgeTriggerEnabled) }
    }
    @Published var pauseEdgeInFullscreen: Bool {
        didSet { defaults.set(pauseEdgeInFullscreen, forKey: Keys.pauseEdgeInFullscreen) }
    }
    @Published var edgeHoverDelayMs: Double {
        didSet { defaults.set(edgeHoverDelayMs, forKey: Keys.edgeHoverDelayMs) }
    }
    /// 会议防打扰护盾截止时间（仅本次运行有效，护盾开启期间临时暂停边缘滑出）
    @Published var meetingShieldUntil: Date? = nil
    var isMeetingShieldActive: Bool {
        guard let until = meetingShieldUntil else { return false }
        return until > Date()
    }
    @Published var menuBarDisplayMode: MenuBarDisplayMode {
        didSet { defaults.set(menuBarDisplayMode.rawValue, forKey: Keys.menuBarDisplayMode) }
    }
    @Published var hotKeyPreset: HotKeyPreset {
        didSet { defaults.set(hotKeyPreset.rawValue, forKey: Keys.hotKeyPreset) }
    }
    @Published var hiddenCalendarIDs: Set<String> {
        didSet { defaults.set(Array(hiddenCalendarIDs), forKey: Keys.hiddenCalendarIDs) }
    }
    @Published var meetingAlertEnabled: Bool {
        didSet { defaults.set(meetingAlertEnabled, forKey: Keys.meetingAlertEnabled) }
    }
    @Published var meetingAlertLeadMinutes: Int {
        didSet { defaults.set(meetingAlertLeadMinutes, forKey: Keys.meetingAlertLeadMinutes) }
    }
    @Published var meetingAlertOnlyWithLink: Bool {
        didSet { defaults.set(meetingAlertOnlyWithLink, forKey: Keys.meetingAlertOnlyWithLink) }
    }
    @Published var customMeetingDomains: String {
        didSet { defaults.set(customMeetingDomains, forKey: Keys.customMeetingDomains) }
    }
    @Published var defaultFocusMinutes: Int {
        didSet { defaults.set(defaultFocusMinutes, forKey: Keys.defaultFocusMinutes) }
    }
    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }
    @Published var worldClockEnabled: Bool {
        didSet { defaults.set(worldClockEnabled, forKey: Keys.worldClockEnabled) }
    }
    @Published var worldClockTimeZoneIDs: [String] {
        didSet { defaults.set(worldClockTimeZoneIDs, forKey: Keys.worldClockTimeZoneIDs) }
    }
    @Published var windowStyle: WindowPresentationStyle {
        didSet { defaults.set(windowStyle.rawValue, forKey: Keys.windowStyle) }
    }
    @Published var markWriteExportFolder: String {
        didSet { defaults.set(markWriteExportFolder, forKey: Keys.markWriteExportFolder) }
    }
    @Published var syncSuiteAppearance: Bool {
        didSet { defaults.set(syncSuiteAppearance, forKey: Keys.syncSuiteAppearance) }
    }
    @Published var showChineseCalendar: Bool {
        didSet { defaults.set(showChineseCalendar, forKey: Keys.showChineseCalendar) }
    }
    @Published var ambientSoundProfile: AmbientSoundProfile {
        didSet { defaults.set(ambientSoundProfile.rawValue, forKey: Keys.ambientSoundProfile) }
    }
    @Published var isPinned: Bool = false
    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginError: String = ""

    init(userDefaults: UserDefaults = .standard, syncLoginItem: Bool = true) {
        self.defaults = userDefaults

        self.appearanceMode = AppearanceMode(rawValue: userDefaults.string(forKey: Keys.appearance) ?? "") ?? .system
        self.panelEdge = PanelEdge(rawValue: userDefaults.string(forKey: Keys.panelEdge) ?? "") ?? .right
        self.edgeTriggerEnabled = userDefaults.object(forKey: Keys.edgeTriggerEnabled) as? Bool ?? true
        self.pauseEdgeInFullscreen = userDefaults.object(forKey: Keys.pauseEdgeInFullscreen) as? Bool ?? true
        self.edgeHoverDelayMs = userDefaults.object(forKey: Keys.edgeHoverDelayMs) as? Double ?? 0
        self.menuBarDisplayMode = MenuBarDisplayMode(rawValue: userDefaults.string(forKey: Keys.menuBarDisplayMode) ?? "") ?? .nextEvent
        self.hotKeyPreset = HotKeyPreset(rawValue: userDefaults.string(forKey: Keys.hotKeyPreset) ?? "") ?? .optionSpace
        self.hiddenCalendarIDs = Set(userDefaults.stringArray(forKey: Keys.hiddenCalendarIDs) ?? [])
        self.meetingAlertEnabled = userDefaults.object(forKey: Keys.meetingAlertEnabled) as? Bool ?? true
        self.meetingAlertLeadMinutes = userDefaults.object(forKey: Keys.meetingAlertLeadMinutes) as? Int ?? 2
        self.meetingAlertOnlyWithLink = userDefaults.object(forKey: Keys.meetingAlertOnlyWithLink) as? Bool ?? false
        self.customMeetingDomains = userDefaults.string(forKey: Keys.customMeetingDomains) ?? ""
        self.defaultFocusMinutes = userDefaults.object(forKey: Keys.defaultFocusMinutes) as? Int ?? 25
        self.language = AppLanguage(rawValue: userDefaults.string(forKey: Keys.language) ?? "") ?? .system
        self.worldClockEnabled = userDefaults.object(forKey: Keys.worldClockEnabled) as? Bool ?? false
        self.worldClockTimeZoneIDs = userDefaults.stringArray(forKey: Keys.worldClockTimeZoneIDs)
            ?? ["America/Los_Angeles", "Europe/London", "Asia/Tokyo"]
        self.windowStyle = WindowPresentationStyle(rawValue: userDefaults.string(forKey: Keys.windowStyle) ?? "") ?? .edgeSidebar
        self.markWriteExportFolder = userDefaults.string(forKey: Keys.markWriteExportFolder) ?? "~/Documents/MarkWrite"
        self.syncSuiteAppearance = userDefaults.object(forKey: Keys.syncSuiteAppearance) as? Bool ?? true
        self.showChineseCalendar = userDefaults.object(forKey: Keys.showChineseCalendar) as? Bool ?? true
        self.ambientSoundProfile = AmbientSoundProfile(rawValue: userDefaults.string(forKey: Keys.ambientSoundProfile) ?? "") ?? .rain

        if syncLoginItem {
            refreshLaunchAtLoginStatus()
        }

        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            appearanceObserver = DistributedNotificationCenter.default().addObserver(
                forName: SuiteBridge.EventName.appearanceChanged,
                object: nil,
                queue: .main
            ) { [weak self] note in
                guard let self else { return }
                if let src = note.userInfo?["source"] as? String, src == "CalendarTodo" { return }
                guard let raw = note.userInfo?["mode"] as? String else { return }
                self.applyRemoteAppearance(raw)
            }
        }
    }

    func applyRemoteAppearance(_ rawMode: String) {
        guard syncSuiteAppearance,
              let mapped = AppearanceMode(rawValue: rawMode),
              mapped != appearanceMode else { return }
        isApplyingRemoteAppearance = true
        appearanceMode = mapped
        isApplyingRemoteAppearance = false
    }

    deinit {
        if let appearanceObserver {
            DistributedNotificationCenter.default().removeObserver(appearanceObserver)
        }
    }

    var parsedCustomMeetingDomains: [String] {
        customMeetingDomains
            .components(separatedBy: CharacterSet(charactersIn: ",;\n "))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
    }

    func toggleWorldClockCity(_ tzID: String) {
        if let idx = worldClockTimeZoneIDs.firstIndex(of: tzID) {
            worldClockTimeZoneIDs.remove(at: idx)
        } else if worldClockTimeZoneIDs.count < 4 {
            worldClockTimeZoneIDs.append(tzID)
        }
    }

    func isCalendarVisible(_ id: String) -> Bool {
        !hiddenCalendarIDs.contains(id)
    }

    func toggleCalendarVisibility(_ id: String) {
        if hiddenCalendarIDs.contains(id) {
            hiddenCalendarIDs.remove(id)
        } else {
            hiddenCalendarIDs.insert(id)
        }
    }

    func refreshLaunchAtLoginStatus() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = ""
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLaunchAtLoginStatus()
        } catch {
            launchAtLoginError = "更新开机启动失败：\(error.localizedDescription)"
            refreshLaunchAtLoginStatus()
        }
    }
}

enum MenuBarSummaryFormatter {
    static func title(
        mode: MenuBarDisplayMode,
        events: [CalendarEvent],
        todos: [TodoItem],
        now: Date = Date()
    ) -> String {
        let cal = Calendar.current
        switch mode {
        case .iconOnly:
            return ""
        case .todoCount:
            let remaining = todos.filter { !$0.isCompleted && cal.isDateInToday($0.date) }.count
            return remaining > 0 ? " \(remaining)" : ""
        case .nextEvent:
            let todayStart = cal.startOfDay(for: now)
            let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!
            let timedToday = events
                .filter { !$0.isAllDay && $0.startDate < tomorrowStart && $0.endDate > now }
                .sorted { $0.startDate < $1.startDate }

            guard let event = timedToday.first else { return "" }
            let shortTitle = truncated(event.title, maxLength: 10)
            if event.startDate <= now {
                return " 进行中 \(shortTitle)"
            }
            let minutes = max(1, Int(ceil(event.startDate.timeIntervalSince(now) / 60)))
            if minutes < 60 {
                return " \(minutes)m \(shortTitle)"
            }
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? " \(hours)h \(shortTitle)" : " \(hours)h\(rem)m \(shortTitle)"
        }
    }

    private static func truncated(_ value: String, maxLength: Int) -> String {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > maxLength else { return clean }
        return String(clean.prefix(maxLength)) + "…"
    }
}
