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
    let hourlyActiveMinutes: [Int]?

    init(
        version: Int,
        updatedAt: String,
        today: String,
        operations: Int,
        activeSeconds: Int,
        focusBlockCount: Int,
        focusSeconds: Int,
        topCategories: [CategoryStat],
        last7Days: [DayPoint],
        hourlyActiveMinutes: [Int]? = nil
    ) {
        self.version = version
        self.updatedAt = updatedAt
        self.today = today
        self.operations = operations
        self.activeSeconds = activeSeconds
        self.focusBlockCount = focusBlockCount
        self.focusSeconds = focusSeconds
        self.topCategories = topCategories
        self.last7Days = last7Days
        self.hourlyActiveMinutes = hourlyActiveMinutes
    }

    var total7DayActiveMinutes: Int {
        last7Days.reduce(0) { $0 + $1.activeSeconds } / 60
    }

    var todayActiveMinutes: Int {
        activeSeconds / 60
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

struct MarkWriteChapterBinding: Equatable {
    let fileURL: URL
    let targetWords: Int?
    let currentWords: Int?

    var fileName: String { fileURL.lastPathComponent }

    var progress: Double? {
        guard let target = targetWords, target > 0, let current = currentWords else { return nil }
        return min(1.0, Double(max(0, current)) / Double(target))
    }
}

enum MarkWriteChapterParser {
    private static let goalWordsRegex = try! NSRegularExpression(pattern: #"#(\d{2,6})字"#)
    private static let wordCountLock = NSLock()
    private static var wordCountCache: [String: (mtime: TimeInterval, size: Int, words: Int)] = [:]

    static func parse(from notes: String, countWords: Bool = true) -> MarkWriteChapterBinding? {
        guard !notes.isEmpty else { return nil }
        var detectedPath: String?
        var targetWords: Int?

        for rawLine in notes.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            if detectedPath == nil {
                if let range = line.range(of: "markwrite://open?", options: .caseInsensitive) {
                    let candidate = String(line[range.lowerBound...])
                        .split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
                    if let url = URL(string: candidate),
                       let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
                       let pathVal = comps.queryItems?.first(where: { $0.name.lowercased() == "path" })?.value,
                       !pathVal.isEmpty {
                        detectedPath = (pathVal as NSString).expandingTildeInPath
                    }
                } else {
                    for prefix in ["墨写:", "墨写：", "markwrite:", "MarkWrite:"] {
                        if line.hasPrefix(prefix) {
                            let rest = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
                            if !rest.isEmpty {
                                detectedPath = (rest as NSString).expandingTildeInPath
                                break
                            }
                        }
                    }
                }
            }

            if targetWords == nil {
                targetWords = extractGoalWords(from: line)
            }
        }

        guard let path = detectedPath else { return nil }
        let fileURL = URL(fileURLWithPath: path)
        let words = countWords ? wordCount(at: fileURL) : nil
        return MarkWriteChapterBinding(fileURL: fileURL, targetWords: targetWords, currentWords: words)
    }

    static func strippingBindingLines(from notes: String) -> String {
        notes
            .components(separatedBy: .newlines)
            .filter { raw in
                let line = raw.trimmingCharacters(in: .whitespaces)
                let lower = line.lowercased()
                if lower.hasPrefix("markwrite://open?") { return false }
                if lower.hasPrefix("markwrite:") || line.hasPrefix("墨写:") || line.hasPrefix("墨写：") { return false }
                if lower.hasPrefix("goal:") || line.hasPrefix("目标:") || line.hasPrefix("目标：") { return false }
                return true
            }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func extractGoalWords(from line: String) -> Int? {
        let lower = line.lowercased()
        for prefix in ["目标:", "目标：", "goal:"] {
            if lower.hasPrefix(prefix) {
                let digits = line.dropFirst(prefix.count).filter(\.isNumber)
                if let n = Int(digits), n > 0 { return n }
            }
        }
        if line.contains("#"),
           let match = goalWordsRegex.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)),
           let r = Range(match.range(at: 1), in: line),
           let n = Int(line[r]), n > 0 {
            return n
        }
        return nil
    }

    static func wordCount(at url: URL) -> Int? {
        let path = url.path
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let sizeNum = attrs[.size] as? NSNumber else {
            return nil
        }
        let size = sizeNum.intValue
        guard size <= 2_000_000 else { return nil }
        let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0

        wordCountLock.lock()
        if let cached = wordCountCache[path], cached.mtime == mtime, cached.size == size {
            wordCountLock.unlock()
            return cached.words
        }
        wordCountLock.unlock()

        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let words = countWords(in: text)

        wordCountLock.lock()
        if wordCountCache.count > 128 {
            wordCountCache.removeAll(keepingCapacity: true)
        }
        wordCountCache[path] = (mtime, size, words)
        wordCountLock.unlock()
        return words
    }

    static func countWords(in text: String) -> Int {
        var cjk = 0
        var latinWords = 0
        var inWord = false
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if v < 0x80 {
                // Fast ASCII path (no CharacterSet ObjC bridging).
                let isAlnum = (v >= 0x30 && v <= 0x39)
                    || (v >= 0x41 && v <= 0x5A)
                    || (v >= 0x61 && v <= 0x7A)
                if isAlnum {
                    if !inWord {
                        latinWords += 1
                        inWord = true
                    }
                } else {
                    inWord = false
                }
            } else if (v >= 0x4E00 && v <= 0x9FFF)
                        || (v >= 0x3400 && v <= 0x4DBF)
                        || (v >= 0xF900 && v <= 0xFAFF) {
                cjk += 1
                inWord = false
            } else if scalar.properties.isAlphabetic || scalar.properties.numericType != nil {
                if !inWord {
                    latinWords += 1
                    inWord = true
                }
            } else {
                inWord = false
            }
        }
        return cjk + latinWords
    }
}

enum SuiteBridge {
    enum EventName {
        static let projectActivated = Notification.Name("com.wanglinwuying.suite.project.activated")
        static let focusStarted = Notification.Name("com.wanglinwuying.suite.focus.started")
        static let focusEnded = Notification.Name("com.wanglinwuying.suite.focus.ended")
        static let meetingStarting = Notification.Name("com.wanglinwuying.suite.meeting.starting")
        static let appearanceChanged = Notification.Name("com.wanglinwuying.suite.appearance.changed")
        static let presetApplied = Notification.Name("com.wanglinwuying.suite.preset.applied")
    }

    static func projectName(fromActivatedUserInfo userInfo: [AnyHashable: Any]?) -> String? {
        guard let raw = userInfo?["projectName"] as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(80))
    }

    static func readWorkbenchActiveProject(from url: URL? = nil) -> String? {
        let targetURL: URL = url ?? {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            return base.appendingPathComponent("com.wanglinwuying.personal-workbench/widget-snapshot.json")
        }()
        guard let data = try? Data(contentsOf: targetURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = obj["activeProjectName"] as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(80))
    }

    static func workbenchURL(projectName: String?) -> URL? {
        var comps = URLComponents()
        comps.scheme = "suworkbench"
        let clean = projectName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if clean.isEmpty {
            comps.host = "home"
        } else {
            comps.host = "project"
            comps.queryItems = [URLQueryItem(name: "name", value: clean)]
        }
        return comps.url
    }

    static func openWorkbench(projectName: String?) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
              let url = workbenchURL(projectName: projectName) else { return }
        NSWorkspace.shared.open(url)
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

    static func postAppearanceChanged(mode: String) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        DistributedNotificationCenter.default().postNotificationName(
            EventName.appearanceChanged,
            object: nil,
            userInfo: ["mode": mode, "source": "CalendarTodo"],
            deliverImmediately: true
        )
    }

    static func postScenePreset(_ mode: String) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        DistributedNotificationCenter.default().postNotificationName(
            EventName.presetApplied,
            object: nil,
            userInfo: ["mode": mode, "source": "CalendarTodo"],
            deliverImmediately: true
        )
    }
}
