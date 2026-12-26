import Foundation

struct ParsedTodoDraft: Equatable {
    let title: String
    let date: Date?
    let priority: Priority?
    let recurrence: RecurrenceRuleOption?

    init(title: String, date: Date?, priority: Priority?, recurrence: RecurrenceRuleOption? = nil) {
        self.title = title
        self.date = date
        self.priority = priority
        self.recurrence = recurrence
    }

    var hasMetadata: Bool {
        date != nil || priority != nil || (recurrence != nil && recurrence != RecurrenceRuleOption.none)
    }
}

enum NaturalLanguageTodoParser {
    private static let priorityRules: [(regex: NSRegularExpression, priority: Priority)] = [
        ("(?i)(?:^|\\s)[!！](?:高|high|p1)(?=\\s|$)", .high),
        ("(?i)(?:^|\\s)[!！](?:中|med|medium|p2)(?=\\s|$)", .medium),
        ("(?i)(?:^|\\s)[!！](?:低|low|p3)(?=\\s|$)", .low),
        ("(?:^|\\s)(?:高优先级|高优|紧急)(?=\\s|$)", .high),
        ("(?:^|\\s)(?:中优先级|中优)(?=\\s|$)", .medium),
        ("(?:^|\\s)(?:低优先级|低优)(?=\\s|$)", .low)
    ].compactMap { (p, pr) in (try? NSRegularExpression(pattern: p)).map { ($0, pr) } }

    private static let recurrenceRules: [(regex: NSRegularExpression, rule: RecurrenceRuleOption)] = [
        ("(?i)(?:每个工作日|工作日|every\\s+weekday|weekdays)", .weekdays),
        ("(?i)(?:每天|每日|every\\s+day|daily)", .daily),
        ("(?i)(?:每月|every\\s+month|monthly)", .monthly),
        ("(?i)(?:每周|每星期|every\\s+week|weekly)", .weekly)
    ].compactMap { (p, r) in (try? NSRegularExpression(pattern: p)).map { ($0, r) } }

    private static let enRelativeRules: [(regex: NSRegularExpression, offset: Int, defHour: Int?)] = [
        ("(?i)\\btomorrow\\b", 1, 9),
        ("(?i)\\btonight\\b", 0, 21),
        ("(?i)\\btoday\\b", 0, nil)
    ].compactMap { (p, o, h) in (try? NSRegularExpression(pattern: p)).map { ($0, o, h) } }

    private static let zhMonthDayRegex = try! NSRegularExpression(pattern: "(\\d{1,2})月(\\d{1,2})[日号]?")
    private static let zhWeekdayRegex = try! NSRegularExpression(pattern: "(下周|下星期|本周|这周|周|星期)([一二三四五六日天])")
    private static let enWeekdayRegex = try! NSRegularExpression(pattern: "(?i)\\b(next\\s+)?(mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\\b")
    private static let enTimeRegex = try! NSRegularExpression(pattern: "(?i)\\b(\\d{1,2})(?::(\\d{2}))?\\s*(am|pm)\\b")
    private static let colonTimeRegex = try! NSRegularExpression(pattern: "(上午|早上|清晨|中午|下午|晚上|晚)?\\s*(\\d{1,2})[:：](\\d{2})")
    private static let zhClockRegex = try! NSRegularExpression(pattern: "(上午|早上|清晨|中午|下午|晚上|晚)?\\s*(\\d{1,2})点(?:(半)|(\\d{1,2})分?)?")
    private static let zhPeriodRegex = try! NSRegularExpression(pattern: "(上午|早上|中午|下午|晚上)")
    private static let trimEdgeChars = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,。:："))

    static func parse(_ input: String, referenceDate: Date = Date(), calendar: Calendar = .current) -> ParsedTodoDraft {
        var working = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !working.isEmpty else {
            return ParsedTodoDraft(title: "", date: nil, priority: nil, recurrence: nil)
        }

        var detectedPriority: Priority?
        var detectedRecurrence: RecurrenceRuleOption?
        var targetDay: Date?
        var defaultHour: Int?
        var explicitHour: Int?
        var explicitMinute: Int = 0
        var meridiem: String?

        // 1. Priority markers (ZH + EN)
        for (regex, prio) in priorityRules {
            if let match = firstMatch(regex, in: working) {
                detectedPriority = prio
                working = removing(match.range, from: working)
                break
            }
        }

        // 2. Recurrence markers (ZH + EN)
        for (regex, rule) in recurrenceRules {
            if let match = firstMatch(regex, in: working) {
                detectedRecurrence = rule
                working = removing(match.range, from: working)
                break
            }
        }

        let startOfToday = calendar.startOfDay(for: referenceDate)

        // 3. Relative day words (ZH + EN)
        let relativeDays: [(String, Int, Int?, String?)] = [
            ("大后天", 3, 9, nil),
            ("后天", 2, 9, nil),
            ("明早", 1, 9, "早"),
            ("明晚", 1, 20, "晚"),
            ("明天", 1, 9, nil),
            ("今晚", 0, 21, "晚"),
            ("今天", 0, nil, nil)
        ]
        for (word, offset, defHour, mer) in relativeDays {
            if let range = working.range(of: word) {
                targetDay = calendar.date(byAdding: .day, value: offset, to: startOfToday)
                defaultHour = defHour
                if let mer { meridiem = mer }
                working.removeSubrange(range)
                break
            }
        }

        if targetDay == nil {
            for (regex, offset, defHour) in enRelativeRules {
                if let match = firstMatch(regex, in: working) {
                    targetDay = calendar.date(byAdding: .day, value: offset, to: startOfToday)
                    defaultHour = defHour
                    working = removing(match.range, from: working)
                    break
                }
            }
        }

        // 4. Explicit M月d日/号
        if targetDay == nil, working.contains("月"),
           let match = firstMatch(zhMonthDayRegex, in: working),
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

        // 5. Weekday expressions (ZH + EN)
        if targetDay == nil, let match = firstMatch(zhWeekdayRegex, in: working),
           let prefix = substring(match.range(at: 1), in: working),
           let dayChar = substring(match.range(at: 2), in: working),
           let targetWeekday = weekdayNumber(for: dayChar) {
            let forceNextWeek = prefix == "下周" || prefix == "下星期"
            targetDay = resolveWeekday(targetWeekday, forceNextWeek: forceNextWeek, from: startOfToday, calendar: calendar)
            defaultHour = 9
            working = removing(match.range, from: working)
        } else if targetDay == nil,
                  let match = firstMatch(enWeekdayRegex, in: working),
                  let dayWord = substring(match.range(at: 2), in: working),
                  let targetWeekday = englishWeekdayNumber(for: dayWord) {
            let forceNext = substring(match.range(at: 1), in: working) != nil
            targetDay = resolveWeekday(targetWeekday, forceNextWeek: forceNext, from: startOfToday, calendar: calendar)
            defaultHour = 9
            working = removing(match.range, from: working)
        }

        // 6. Time expressions (EN 3pm / 3:30pm, 24h HH:mm, ZH 下午3点半)
        if let match = firstMatch(enTimeRegex, in: working),
           let hStr = substring(match.range(at: 1), in: working),
           let ampm = substring(match.range(at: 3), in: working)?.lowercased(),
           let rawH = Int(hStr), (1...12).contains(rawH) {
            var h = rawH
            if ampm == "pm" && h < 12 { h += 12 }
            if ampm == "am" && h == 12 { h = 0 }
            explicitHour = h
            explicitMinute = Int(substring(match.range(at: 2), in: working) ?? "0") ?? 0
            working = removing(match.range, from: working)
        } else if let match = firstMatch(colonTimeRegex, in: working),
                  let hStr = substring(match.range(at: 2), in: working),
                  let mStr = substring(match.range(at: 3), in: working),
                  let h = Int(hStr), let m = Int(mStr), (0...23).contains(h), (0...59).contains(m) {
            let period = substring(match.range(at: 1), in: working) ?? meridiem
            explicitHour = adjustedHour(h, period: period)
            explicitMinute = m
            working = removing(match.range, from: working)
        } else if let match = firstMatch(zhClockRegex, in: working),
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
        } else if let match = firstMatch(zhPeriodRegex, in: working),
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

        // Compose final Date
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

        let cleanedTitle = collapseWhitespace(working)
            .trimmingCharacters(in: trimEdgeChars)

        return ParsedTodoDraft(
            title: cleanedTitle.isEmpty ? input.trimmingCharacters(in: .whitespacesAndNewlines) : cleanedTitle,
            date: resolvedDate,
            priority: detectedPriority,
            recurrence: detectedRecurrence
        )
    }

    private static func collapseWhitespace(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        var prevWasSpace = false
        for ch in text {
            if ch.isWhitespace {
                if !prevWasSpace {
                    out.append(" ")
                    prevWasSpace = true
                }
            } else {
                out.append(ch)
                prevWasSpace = false
            }
        }
        return out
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

    private static func englishWeekdayNumber(for word: String) -> Int? {
        switch word.lowercased().prefix(3) {
        case "sun": return 1
        case "mon": return 2
        case "tue": return 3
        case "wed": return 4
        case "thu": return 5
        case "fri": return 6
        case "sat": return 7
        default: return nil
        }
    }

    private static func resolveWeekday(_ target: Int, forceNextWeek: Bool, from startOfToday: Date, calendar: Calendar) -> Date? {
        let current = calendar.component(.weekday, from: startOfToday)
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

    private static func firstMatch(_ regex: NSRegularExpression, in text: String) -> NSTextCheckingResult? {
        let range = NSRange(location: 0, length: (text as NSString).length)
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
