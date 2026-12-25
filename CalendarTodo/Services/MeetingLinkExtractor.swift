import Foundation

struct MeetingLink: Equatable {
    let url: URL
    let provider: String
}

enum MeetingLinkExtractor {
    private static let providers: [(hostFragment: String, name: String)] = [
        ("meeting.tencent.com", "腾讯会议"),
        ("voovmeeting.com", "VooV"),
        ("vc.feishu.cn", "飞书会议"),
        ("meetings.feishu.cn", "飞书会议"),
        ("vc.larksuite.com", "Lark"),
        ("zoom.us", "Zoom"),
        ("meet.google.com", "Google Meet"),
        ("teams.microsoft.com", "Teams"),
        ("teams.live.com", "Teams"),
        ("meeting.dingtalk.com", "钉钉会议"),
        ("webex.com", "Webex")
    ]

    static func extract(from event: CalendarEvent) -> MeetingLink? {
        extract(url: event.url, location: event.location, notes: event.notes)
    }

    static func extract(url: URL?, location: String, notes: String) -> MeetingLink? {
        if let url, let matched = match(url: url) {
            return matched
        }
        let combined = [location, notes].filter { !$0.isEmpty }.joined(separator: "\n")
        guard !combined.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(combined.startIndex..<combined.endIndex, in: combined)
        for result in detector.matches(in: combined, options: [], range: range) {
            if let candidate = result.url, let matched = match(url: candidate) {
                return matched
            }
        }
        return nil
    }

    private static func match(url: URL) -> MeetingLink? {
        guard let host = url.host?.lowercased() else { return nil }
        for item in providers where host.contains(item.hostFragment) {
            return MeetingLink(url: url, provider: item.name)
        }
        return nil
    }
}
