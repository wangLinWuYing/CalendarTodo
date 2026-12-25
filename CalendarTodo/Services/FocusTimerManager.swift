import Foundation
import AppKit
import UserNotifications

final class FocusTimerManager: ObservableObject {
    @Published var activeTodo: TodoItem?
    @Published var totalSeconds: Int = 25 * 60
    @Published var remainingSeconds: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var didCompleteSession: Bool = false

    private var timer: Timer?
    private let enableSystemAlerts: Bool

    init(enableSystemAlerts: Bool = true) {
        self.enableSystemAlerts = enableSystemAlerts
    }

    deinit {
        timer?.invalidate()
    }

    var isActive: Bool {
        activeTodo != nil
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
        guard let todo = activeTodo else { return nil }
        let title = todo.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let short = title.count > 8 ? String(title.prefix(8)) + "…" : title
        if didCompleteSession {
            return " ✓ \(short)"
        }
        return " \(formattedRemaining) \(short)"
    }

    func start(todo: TodoItem, durationMinutes: Int = 25) {
        timer?.invalidate()
        let seconds = max(1, durationMinutes) * 60
        activeTodo = todo
        totalSeconds = seconds
        remainingSeconds = seconds
        didCompleteSession = false
        isRunning = true
        startTicking()
    }

    func togglePause() {
        guard activeTodo != nil, !didCompleteSession else { return }
        if isRunning {
            timer?.invalidate()
            timer = nil
            isRunning = false
        } else {
            isRunning = true
            startTicking()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        didCompleteSession = false
        activeTodo = nil
        remainingSeconds = totalSeconds
    }

    func tick() {
        guard isRunning, remainingSeconds > 0 else { return }
        remainingSeconds -= 1
        if remainingSeconds == 0 {
            completeSession()
        }
    }

    private func startTicking() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func completeSession() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        didCompleteSession = true

        guard enableSystemAlerts,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }

        NSSound(named: NSSound.Name("Glass"))?.play()
        sendCompletionNotification()
    }

    private func sendCompletionNotification() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            guard granted, let todoTitle = self?.activeTodo?.title else { return }
            let content = UNMutableNotificationContent()
            content.title = "专注时间完成"
            content.body = "已完成「\(todoTitle)」的专注时段，记得勾选完成或休息一下。"
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request)
        }
    }
}
