import Foundation

struct ParsedEventDraft: Equatable {
    let title: String
    let startDate: Date
    let endDate: Date
    let location: String
}

enum NaturalLanguageEventParser {
    private static let locationRegex = try! NSRegularExpression(pattern: "(?:^|\\s)[@＠]([^\\s]+)")
    private static let timeRangeRegex = try! NSRegularExpression(pattern: "(\\d{1,2})[:：](\\d{2})\\s*[-~到至]\\s*(\\d{1,2})[:：](\\d{2})")
    private static let hourDurationRegex = try! NSRegularExpression(pattern: "(?<![0-9A-Za-z])(\\d{1,2})\\s*(小时|个小时|h(?![A-Za-z0-9]))")
    private static let minDurationRegex = try! NSRegularExpression(pattern: "(?<![0-9A-Za-z])(\\d{1,3})\\s*(分钟|分|min(?![A-Za-z0-9])|m(?![A-Za-z0-9]))")

    static func parse(_ input: String, referenceDate: Date = Date(), calendar: Calendar = .current) -> ParsedEventDraft {
        var working = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var location = ""

        // Extract @location token
        if (working.contains("@") || working.contains("＠")),
           let match = firstMatch(locationRegex, in: working),
           let loc = substring(match.range(at: 1), in: working) {
            location = loc
            working = removing(match.range, from: working)
        }

        // Extract explicit time range: HH:mm-HH:mm
        var explicitEndHour: Int?
        var explicitEndMinute: Int?
        var explicitStartHour: Int?
        var explicitStartMinute: Int?

        if let match = firstMatch(timeRangeRegex, in: working),
           let sh = Int(substring(match.range(at: 1), in: working) ?? ""),
           let sm = Int(substring(match.range(at: 2), in: working) ?? ""),
           let eh = Int(substring(match.range(at: 3), in: working) ?? ""),
           let em = Int(substring(match.range(at: 4), in: working) ?? ""),
           (0...23).contains(sh), (0...59).contains(sm), (0...23).contains(eh), (0...59).contains(em) {
            explicitStartHour = sh
            explicitStartMinute = sm
            explicitEndHour = eh
            explicitEndMinute = em
            working = removing(match.range, from: working)
        }

        // Extract duration hint e.g. 1小时 / 30分钟
        var durationMinutes = 60
        if let match = firstMatch(hourDurationRegex, in: working),
           let hrs = Int(substring(match.range(at: 1), in: working) ?? ""), hrs > 0 {
            durationMinutes = hrs * 60
            working = removing(match.range, from: working)
        } else if let match = firstMatch(minDurationRegex, in: working),
                  let mins = Int(substring(match.range(at: 1), in: working) ?? ""), mins >= 5 {
            durationMinutes = mins
            working = removing(match.range, from: working)
        }

        let base = NaturalLanguageTodoParser.parse(working, referenceDate: referenceDate, calendar: calendar)
        var startDate = base.date ?? referenceDate

        if let sh = explicitStartHour, let sm = explicitStartMinute {
            var comps = calendar.dateComponents([.year, .month, .day], from: startDate)
            comps.hour = sh
            comps.minute = sm
            startDate = calendar.date(from: comps) ?? startDate
        }

        let endDate: Date
        if let eh = explicitEndHour, let em = explicitEndMinute {
            var comps = calendar.dateComponents([.year, .month, .day], from: startDate)
            comps.hour = eh
            comps.minute = em
            let candidate = calendar.date(from: comps) ?? startDate.addingTimeInterval(3600)
            endDate = candidate > startDate ? candidate : startDate.addingTimeInterval(3600)
        } else {
            endDate = startDate.addingTimeInterval(TimeInterval(durationMinutes * 60))
        }

        let cleanTitle = base.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return ParsedEventDraft(
            title: cleanTitle.isEmpty ? "新建日程" : cleanTitle,
            startDate: startDate,
            endDate: endDate,
            location: location
        )
    }

    private static func firstMatch(_ regex: NSRegularExpression, in text: String) -> NSTextCheckingResult? {
        return regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: (text as NSString).length))
    }

    private static func substring(_ nsRange: NSRange, in text: String) -> String? {
        guard nsRange.location != NSNotFound, let range = Range(nsRange, in: text) else { return nil }
        return String(text[range])
    }

    private static func removing(_ nsRange: NSRange, from text: String) -> String {
        guard nsRange.location != NSNotFound, let range = Range(nsRange, in: text) else { return text }
        var copy = text
        copy.replaceSubrange(range, with: " ")
        return copy
    }
}
