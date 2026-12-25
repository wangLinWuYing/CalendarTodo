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

enum SuiteBridge {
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

    static func loadActivityLoggerSnapshot(from url: URL = defaultActivityLoggerURL) -> ActivityLoggerBridgeSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ActivityLoggerBridgeSnapshot.self, from: data)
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
}
