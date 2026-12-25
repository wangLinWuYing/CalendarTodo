import AppKit
import Foundation

struct ActivityLoggerBridgeSnapshot: Codable, Equatable {
    struct DayPoint: Codable, Equatable {
        let day: String
        let operations: Int
        let activeSeconds: Int
    }

    struct CategoryStat: Codable, Equatable {
        let name: String
        let operations: Int
        let activeSeconds: Int
    }

    let version: Int
    let updatedAt: String
    let today: String
    let operations: Int
    let activeSeconds: Int
    let focusBlockCount: Int
    let focusSeconds: Int
    let topCategories: [CategoryStat]
    let last7Days: [DayPoint]

    var total7DayActiveMinutes: Int {
        last7Days.reduce(0) { $0 + $1.activeSeconds } / 60
    }

    var focusMinutes: Int {
        focusSeconds / 60
    }
}

struct ClipStackBridgeSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable {
        let kindRaw: String
        let preview: String
        let alias: String?
    }

    let items: [Item]
}

struct MarkWriteBridgeSnapshot: Codable, Equatable {
    let version: Int
    let updatedAt: String
    let today: String
    let workspaceName: String
    let activeDocumentName: String
    let todayWordsDelta: Int
    let activeDocumentWords: Int
    let writingMinutes: Int
}

enum SuiteBridge {
    enum EventName {
        static let focusStarted = Notification.Name("com.wanglinwuying.suite.focus.started")
        static let focusEnded = Notification.Name("com.wanglinwuying.suite.focus.ended")
        static let meetingStarting = Notification.Name("com.wanglinwuying.suite.meeting.starting")
    }

    static var defaultActivityLoggerURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("ActivityLogger/widget-snapshot.json")
    }

    static var defaultClipStackURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("ClipStack/widget-snapshot.json")
    }

    static var defaultMarkWriteURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("墨写/widget-snapshot.json")
    }

    static func loadActivityLoggerSnapshot(from url: URL = defaultActivityLoggerURL) -> ActivityLoggerBridgeSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ActivityLoggerBridgeSnapshot.self, from: data)
    }

    static func loadMarkWriteSnapshot(from url: URL = defaultMarkWriteURL) -> MarkWriteBridgeSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(MarkWriteBridgeSnapshot.self, from: data)
    }

    static func loadLatestClipText(
        clipStackURL: URL = defaultClipStackURL,
        fallbackPasteboard: String? = NSPasteboard.general.string(forType: .string)
    ) -> String? {
        if let pb = fallbackPasteboard?.trimmingCharacters(in: .whitespacesAndNewlines), !pb.isEmpty {
            return String(pb.prefix(200))
        }
        guard let data = try? Data(contentsOf: clipStackURL),
              let snap = try? JSONDecoder().decode(ClipStackBridgeSnapshot.self, from: data),
              let first = snap.items.first(where: { !$0.preview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            return nil
        }
        return first.preview.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func exportMarkdown(
        content: String,
        fileName: String,
        toFolder folderPath: String
    ) throws -> URL {
        let expanded = (folderPath as NSString).expandingTildeInPath
        let dirURL = URL(fileURLWithPath: expanded, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        let fileURL = dirURL.appendingPathComponent(fileName)
        try content.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }

    static func markWriteOpenURL(for fileURL: URL) -> URL? {
        var comps = URLComponents()
        comps.scheme = "markwrite"
        comps.host = "open"
        comps.queryItems = [URLQueryItem(name: "path", value: fileURL.path)]
        return comps.url
    }

    static func isSchemeInstalled(_ scheme: String) -> Bool {
        guard let url = URL(string: "\(scheme)://") else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: url) != nil
    }

    static func openInMarkWrite(_ fileURL: URL) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        if isSchemeInstalled("markwrite"), let url = markWriteOpenURL(for: fileURL) {
            NSWorkspace.shared.open(url)
        }
    }

    static func postFocusStarted(project: String, minutes: Int) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        DistributedNotificationCenter.default().postNotificationName(
            EventName.focusStarted,
            object: nil,
            userInfo: [
                "project": project,
                "minutes": max(1, minutes),
                "source": "CalendarTodo",
            ],
            deliverImmediately: true
        )
    }

    static func postFocusEnded(project: String, elapsedSeconds: Int, completed: Bool) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        DistributedNotificationCenter.default().postNotificationName(
            EventName.focusEnded,
            object: nil,
            userInfo: [
                "project": project,
                "elapsedSeconds": max(0, elapsedSeconds),
                "completed": completed,
                "source": "CalendarTodo",
            ],
            deliverImmediately: true
        )
    }

    static func postMeetingStarting(title: String, minutesUntilStart: Int, durationMinutes: Int) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        DistributedNotificationCenter.default().postNotificationName(
            EventName.meetingStarting,
            object: nil,
            userInfo: [
                "title": title,
                "minutesUntilStart": max(0, minutesUntilStart),
                "durationMinutes": max(15, min(180, durationMinutes)),
                "source": "CalendarTodo",
            ],
            deliverImmediately: true
        )
    }
}
