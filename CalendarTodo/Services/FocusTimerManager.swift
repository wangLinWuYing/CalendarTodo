import Foundation
import AppKit
import UserNotifications

enum FocusPhase: String {
    case focus
    case shortBreak

    var label: String {
        switch self {
        case .focus: return "专注中"
        case .shortBreak: return "短休中"
        }
    }
}

struct FocusDayStats: Codable, Equatable {
    var sessions: Int = 0
    var totalMinutes: Int = 0
}

final class FocusTimerManager: ObservableObject {
    /// Separate ObservableObject for 1 Hz countdown ticks so ticking does NOT invalidate the entire SwiftUI view tree.
    final class TickState: ObservableObject {
        @Published var remainingSeconds: Int = 25 * 60
    }

    let tickState = TickState()

    @Published var activeTodo: TodoItem?
    @Published var phase: FocusPhase = .focus
    @Published var totalSeconds: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var didCompleteSession: Bool = false
    @Published var isAmbientNoiseEnabled: Bool = false
    @Published var dailyStats: [String: FocusDayStats] = [:]

    var remainingSeconds: Int {
        get { tickState.remainingSeconds }
        set { tickState.remainingSeconds = newValue }
    }

    private let ambientNoise = AmbientNoiseGenerator()

    private let statsKey = "focus_daily_stats_v1"
    private let defaults: UserDefaults
    private var timer: Timer?
    private let enableSystemAlerts: Bool

    init(userDefaults: UserDefaults = .standard, enableSystemAlerts: Bool = true) {
        self.defaults = userDefaults
        self.enableSystemAlerts = enableSystemAlerts
        loadStats()
    }

    deinit {
        timer?.invalidate()
    }

    var isActive: Bool {
        activeTodo != nil || phase == .shortBreak && (isRunning || didCompleteSession)
    }

    var todayStats: FocusDayStats {
        dailyStats[Self.dayKey(for: Date())] ?? FocusDayStats()
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(max(Double(totalSeconds - remainingSeconds) / Double(totalSeconds), 0), 1)
    }

    var formattedRemaining: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var menuBarTitle: String? {
        guard isActive else { return nil }
        if phase == .shortBreak {
            return didCompleteSession ? " ✓ 休息结束" : " ☕ \(formattedRemaining)"
        }
        guard let todo = activeTodo else { return nil }
        let title = todo.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let short = title.count > 8 ? String(title.prefix(8)) + "…" : title
        if didCompleteSession {
            return " ✓ \(short)"
        }
        return " \(formattedRemaining) \(short)"
    }

    func startQuickFocus(title: String, durationMinutes: Int = 25) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let synthetic = TodoItem(
            title: clean.isEmpty ? "自由专注" : String(clean.prefix(80)),
            date: Date(),
            isCompleted: false
        )
        start(todo: synthetic, durationMinutes: durationMinutes)
    }

    func start(todo: TodoItem, durationMinutes: Int = 25) {
        if phase == .focus, !didCompleteSession, let previous = activeTodo {
            let elapsed = max(0, totalSeconds - remainingSeconds)
            SuiteBridge.postFocusEnded(project: previous.title, elapsedSeconds: elapsed, completed: false)
        }
        timer?.invalidate()
        let seconds = max(1, durationMinutes) * 60
        phase = .focus
        activeTodo = todo
        totalSeconds = seconds
        remainingSeconds = seconds
        didCompleteSession = false
        isRunning = true
        startTicking()
        SuiteBridge.postFocusStarted(project: todo.title, minutes: durationMinutes)
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
           let binding = MarkWriteChapterParser.parse(from: todo.notes, countWords: false) {
            SuiteBridge.openInMarkWrite(binding.fileURL)
        }
    }

    func startShortBreak(minutes: Int = 5) {
        timer?.invalidate()
        ambientNoise.stop()
        isAmbientNoiseEnabled = false
        let seconds = max(1, minutes) * 60
        phase = .shortBreak
        totalSeconds = seconds
        remainingSeconds = seconds
        didCompleteSession = false
        isRunning = true
        startTicking()
    }

    func toggleAmbientNoise(profile: AmbientSoundProfile? = nil) {
        let chosen = profile ?? AmbientSoundProfile(rawValue: defaults.string(forKey: "settings.ambientSoundProfile") ?? "") ?? .rain
        ambientNoise.toggle(profile: chosen)
        isAmbientNoiseEnabled = ambientNoise.isPlaying
    }

    func updateAmbientProfile(_ profile: AmbientSoundProfile) {
        ambientNoise.setProfile(profile)
    }

    func togglePause() {
        guard isActive, !didCompleteSession else { return }
        if isRunning {
            timer?.invalidate()
            timer = nil
            isRunning = false
            ambientNoise.stop()
            isAmbientNoiseEnabled = false
        } else {
            isRunning = true
            startTicking()
        }
    }

    func stop() {
        let endedProject = (phase == .focus && !didCompleteSession) ? activeTodo?.title : nil
        let elapsedSeconds = max(0, totalSeconds - remainingSeconds)
        timer?.invalidate()
        timer = nil
        ambientNoise.stop()
        isAmbientNoiseEnabled = false
        isRunning = false
        didCompleteSession = false
        phase = .focus
        activeTodo = nil
        remainingSeconds = totalSeconds
        if let endedProject {
            SuiteBridge.postFocusEnded(project: endedProject, elapsedSeconds: elapsedSeconds, completed: false)
        }
    }

    func tick() {
        guard isRunning, remainingSeconds > 0 else { return }
        remainingSeconds -= 1
        if remainingSeconds == 0 {
            completeSession()
        }
    }

    static func dayKey(for date: Date) -> String {
        CachedFormatters.dayKey(date)
    }

    private func startTicking() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func completeSession() {
        timer?.invalidate()
        timer = nil
        ambientNoise.stop()
        isAmbientNoiseEnabled = false
        isRunning = false
        didCompleteSession = true

        if phase == .focus {
            let key = Self.dayKey(for: Date())
            var current = dailyStats[key] ?? FocusDayStats()
            current.sessions += 1
            current.totalMinutes += max(1, totalSeconds / 60)
            dailyStats[key] = current
            saveStats()
            SuiteBridge.postFocusEnded(
                project: activeTodo?.title ?? "专注",
                elapsedSeconds: totalSeconds,
                completed: true
            )
        }

        guard enableSystemAlerts,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }

        AmbientNoiseGenerator.playGentleChime()
        sendCompletionNotification()
    }

    private func sendCompletionNotification() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let completedPhase = phase
        let completedTitle = activeTodo?.title ?? "当前待办"
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            if completedPhase == .shortBreak {
                content.title = "短休结束"
                content.body = "准备好进入下一轮专注了吗？"
            } else {
                content.title = "专注时间完成"
                content.body = "已完成「\(completedTitle)」的专注时段，记得勾选完成或休息 5 分钟。"
            }
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request)
        }
    }

    private func saveStats() {
        if let data = try? JSONEncoder().encode(dailyStats) {
            defaults.set(data, forKey: statsKey)
        }
    }

    private func loadStats() {
        if let data = defaults.data(forKey: statsKey),
           let decoded = try? JSONDecoder().decode([String: FocusDayStats].self, from: data) {
            dailyStats = decoded
        }
    }
}
