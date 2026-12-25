import Foundation

struct ParsedTodoDraft: Equatable {
    let title: String
    let date: Date?
    let priority: Priority?

    var hasMetadata: Bool {
        date != nil || priority != nil
    }
}

enum NaturalLanguageTodoParser {
    static func parse(_ input: String, referenceDate: Date = Date(), calendar: Calendar = .current) -> ParsedTodoDraft {
        var working = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !working.isEmpty else {
            return ParsedTodoDraft(title: "", date: nil, priority: nil)
        }

        var detectedPriority: Priority?
        var targetDay: Date?
        var defaultHour: Int?
        var explicitHour: Int?
        var explicitMinute: Int = 0
        var meridiem: String?

        // 1. Priority markers
        let priorityPatterns: [(String, Priority)] = [
            ("(?i)(?:^|\\s)[!！](?:高|high|p1)(?=\\s|$)", .high),
            ("(?i)(?:^|\\s)[!！](?:中|med|medium|p2)(?=\\s|$)", .medium),
            ("(?i)(?:^|\\s)[!！](?:低|low|p3)(?=\\s|$)", .low),
            ("(?:^|\\s)(?:高优先级|高优|紧急)(?=\\s|$)", .high),
            ("(?:^|\\s)(?:中优先级|中优)(?=\\s|$)", .medium),
            ("(?:^|\\s)(?:低优先级|低优)(?=\\s|$)", .low)
        ]
        for (pattern, prio) in priorityPatterns {
            if let match = firstMatch(pattern, in: working) {
                detectedPriority = prio
                working = removing(match.range, from: working)
                break
            }
        }

        let startOfToday = calendar.startOfDay(for: referenceDate)

        // 2. Relative day words
        let relativeDays: [(String, Int, Int?)] = [
            ("大后天", 3, 9),
            ("后天", 2, 9),
            ("明早", 1, 9),
            ("明晚", 1, 20),
            ("明天", 1, 9),
            ("今晚", 0, 21),
            ("今天", 0, nil)
        ]
        for (word, offset, defHour) in relativeDays {
            if let range = working.range(of: word) {
                targetDay = calendar.date(byAdding: .day, value: offset, to: startOfToday)
                defaultHour = defHour
                if word == "明晚" || word == "今晚" { meridiem = "晚" }
                if word == "明早" { meridiem = "早" }
                working.removeSubrange(range)
                break
            }
        }

        // 3. Explicit M月d日/号 (if no relative day matched)
        if targetDay == nil, let match = firstMatch("(\\d{1,2})月(\\d{1,2})[日号]?", in: working),
           let mStr = substring(match.range(at: 1), in: working),
           let dStr = substring(match.range(at: 2), in: working),
           let month = Int(mStr), let day = Int(dStr),
           (1...12).contains(month), (1...31).contains(day) {
            var comps = calendar.dateComponents([.year], from: referenceDate)
            comps.month = month
            comps.day = day
            if var candidate = calendar.date(from: comps) {
                if candidate < startOfToday, let nextYear = calendar.date(byAdding: .year, value: 1, to: candidate) {
                    candidate = nextYear
                }
                targetDay = candidate
                defaultHour = 9
                working = removing(match.range, from: working)
            }
        }

        // 4. Weekday expressions (e.g. 下周五 / 周三 / 星期天)
        if targetDay == nil, let match = firstMatch("(下周|下星期|本周|这周|周|星期)([一二三四五六日天])", in: working),
           let prefix = substring(match.range(at: 1), in: working),
           let dayChar = substring(match.range(at: 2), in: working),
           let targetWeekday = weekdayNumber(for: dayChar) {
            let forceNextWeek = prefix == "下周" || prefix == "下星期"
            targetDay = resolveWeekday(targetWeekday, forceNextWeek: forceNextWeek, from: startOfToday, calendar: calendar)
            defaultHour = 9
            working = removing(match.range, from: working)
        }

        // 5. Time expressions: e.g. 下午3点半, 晚上8点15分, 14:30, 9点
        if let match = firstMatch("(上午|早上|清晨|中午|下午|晚上|晚)?\\s*(\\d{1,2})[:：](\\d{2})", in: working),
           let hStr = substring(match.range(at: 2), in: working),
           let mStr = substring(match.range(at: 3), in: working),
           let h = Int(hStr), let m = Int(mStr), (0...23).contains(h), (0...59).contains(m) {
            let period = substring(match.range(at: 1), in: working) ?? meridiem
            explicitHour = adjustedHour(h, period: period)
            explicitMinute = m
            working = removing(match.range, from: working)
        } else if let match = firstMatch("(上午|早上|清晨|中午|下午|晚上|晚)?\\s*(\\d{1,2})点(?:(半)|(\\d{1,2})分?)?", in: working),
                  let hStr = substring(match.range(at: 2), in: working),
                  let h = Int(hStr), (0...23).contains(h) {
            let period = substring(match.range(at: 1), in: working) ?? meridiem
            explicitHour = adjustedHour(h, period: period)
            if substring(match.range(at: 3), in: working) == "半" {
                explicitMinute = 30
            } else if let mStr = substring(match.range(at: 4), in: working), let m = Int(mStr), (0...59).contains(m) {
                explicitMinute = m
            } else {
                explicitMinute = 0
            }
            working = removing(match.range, from: working)
        } else if let match = firstMatch("(上午|早上|中午|下午|晚上)", in: working),
                  let period = substring(match.range(at: 1), in: working) {
            meridiem = period
            switch period {
            case "上午", "早上": defaultHour = 9
            case "中午": defaultHour = 12
            case "下午": defaultHour = 14
            case "晚上": defaultHour = 20
            default: break
            }
            working = removing(match.range, from: working)
        }

        // Compose final Date if any date or time cue was found
        var resolvedDate: Date?
        if targetDay != nil || explicitHour != nil || defaultHour != nil {
            let baseDay = targetDay ?? startOfToday
            var comps = calendar.dateComponents([.year, .month, .day], from: baseDay)
            if let explicitHour {
                comps.hour = explicitHour
                comps.minute = explicitMinute
            } else if let defaultHour {
                comps.hour = defaultHour
                comps.minute = 0
            } else {
                let nowComps = calendar.dateComponents([.hour, .minute], from: referenceDate)
                comps.hour = nowComps.hour
                comps.minute = nowComps.minute
            }
            resolvedDate = calendar.date(from: comps)
        }

        let cleanedTitle = working
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,。:：")))

        return ParsedTodoDraft(
            title: cleanedTitle.isEmpty ? input.trimmingCharacters(in: .whitespacesAndNewlines) : cleanedTitle,
            date: resolvedDate,
            priority: detectedPriority
        )
    }

    private static func adjustedHour(_ hour: Int, period: String?) -> Int {
        guard let period else { return hour }
        switch period {
        case "下午", "晚上", "晚":
            return (1...11).contains(hour) ? hour + 12 : hour
        case "中午":
            return (1...4).contains(hour) ? hour + 12 : hour
        default:
            return hour
        }
    }

    private static func weekdayNumber(for char: String) -> Int? {
        switch char {
        case "日", "天": return 1
        case "一": return 2
        case "二": return 3
        case "三": return 4
        case "四": return 5
        case "五": return 6
        case "六": return 7
        default: return nil
        }
    }

    private static func resolveWeekday(_ target: Int, forceNextWeek: Bool, from startOfToday: Date, calendar: Calendar) -> Date? {
        let current = calendar.component(.weekday, from: startOfToday)
        // Compute Monday-based offset so "下周一" always lands in next calendar week
        let currentMon = (current + 5) % 7
        let targetMon = (target + 5) % 7
        var delta = targetMon - currentMon
        if forceNextWeek {
            delta += 7
        } else if delta < 0 {
            delta += 7
        }
        return calendar.date(byAdding: .day, value: delta, to: startOfToday)
    }

    private static func firstMatch(_ pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, options: [], range: range)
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
