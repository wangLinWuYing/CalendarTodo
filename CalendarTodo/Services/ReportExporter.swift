import Foundation

enum CachedFormatters {
    private static let lock = NSLock()
    private static let monthDayTimeFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M/d HH:mm"
        return f
    }()
    private static let monthDayFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M/d"
        return f
    }()
    private static let yearMonthZHFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy年 M月"
        return f
    }()
    private static let monthDayWeekdayZHFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f
    }()
    private static let weekdayZHFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "E"
        return f
    }()
    private static let weekdayENFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE"
        return f
    }()
    private static var tzTimeFormatters: [String: DateFormatter] = [:]

    /// Fast, zero-DateFormatter `yyyy-MM-dd` in local timezone.
    static func dayKey(_ date: Date) -> String {
        var t = time_t(date.timeIntervalSince1970)
        var tmVal = tm()
        localtime_r(&t, &tmVal)
        let y = Int(tmVal.tm_year) + 1900
        let m = Int(tmVal.tm_mon) + 1
        let d = Int(tmVal.tm_mday)
        return String(unsafeUninitializedCapacity: 10) { buf in
            buf[0] = UInt8(48 + (y / 1000) % 10)
            buf[1] = UInt8(48 + (y / 100) % 10)
            buf[2] = UInt8(48 + (y / 10) % 10)
            buf[3] = UInt8(48 + y % 10)
            buf[4] = 45
            buf[5] = UInt8(48 + m / 10)
            buf[6] = UInt8(48 + m % 10)
            buf[7] = 45
            buf[8] = UInt8(48 + d / 10)
            buf[9] = UInt8(48 + d % 10)
            return 10
        }
    }

    /// Fast, zero-DateFormatter `HH:mm` in local timezone.
    static func hhmm(_ date: Date) -> String {
        var t = time_t(date.timeIntervalSince1970)
        var tmVal = tm()
        localtime_r(&t, &tmVal)
        let h = Int(tmVal.tm_hour)
        let m = Int(tmVal.tm_min)
        return String(unsafeUninitializedCapacity: 5) { buf in
            buf[0] = UInt8(48 + h / 10)
            buf[1] = UInt8(48 + h % 10)
            buf[2] = 58
            buf[3] = UInt8(48 + m / 10)
            buf[4] = UInt8(48 + m % 10)
            return 5
        }
    }

    static func hhmm(_ date: Date, timeZone: TimeZone) -> String {
        lock.lock()
        defer { lock.unlock() }
        let key = timeZone.identifier
        let f: DateFormatter
        if let cached = tzTimeFormatters[key] {
            f = cached
        } else {
            let created = DateFormatter()
            created.timeZone = timeZone
            created.dateFormat = "HH:mm"
            tzTimeFormatters[key] = created
            f = created
        }
        return f.string(from: date)
    }

    static func monthDayTime(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return monthDayTimeFmt.string(from: date)
    }

    static func monthDay(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return monthDayFmt.string(from: date)
    }

    static func yearMonthZH(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return yearMonthZHFmt.string(from: date)
    }

    static func monthDayWeekdayZH(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return monthDayWeekdayZHFmt.string(from: date)
    }

    static func weekday(_ date: Date, language: AppLanguage) -> String {
        lock.lock()
        defer { lock.unlock() }
        return (language.isEnglish ? weekdayENFmt : weekdayZHFmt).string(from: date)
    }
}

enum ReportExporter {
    static func dailyMarkdown(
        date: Date = Date(),
        events: [CalendarEvent],
        todos: [TodoItem],
        focusStats: FocusDayStats,
        activitySnapshot: ActivityLoggerBridgeSnapshot? = nil,
        markWriteSnapshot: MarkWriteBridgeSnapshot? = nil,
        language: AppLanguage = .zh
    ) -> String {
        let dateStr = CachedFormatters.dayKey(date)

        let completed = todos.filter(\.isCompleted)
        let pending = todos.filter { !$0.isCompleted }

        var lines: [String] = []
        if language.isEnglish {
            lines.append("# Daily Summary (\(dateStr))")
            lines.append("")
            lines.append("- Completed: \(completed.count)/\(todos.count) todos")
            lines.append("- Events: \(events.count)")
            if focusStats.sessions > 0 {
                lines.append("- Focus: \(focusStats.sessions) sessions (\(focusStats.totalMinutes) min)")
            }
            if !completed.isEmpty {
                lines.append("")
                lines.append("## Completed")
                for item in completed { lines.append("- [x] \(item.title)") }
            }
            if !pending.isEmpty {
                lines.append("")
                lines.append("## Remaining")
                for item in pending { lines.append("- [ ] \(item.title)") }
            }
            if !events.isEmpty {
                lines.append("")
                lines.append("## Schedule")
                for e in events {
                    let t = e.isAllDay ? "All-day" : "\(CachedFormatters.hhmm(e.startDate))-\(CachedFormatters.hhmm(e.endDate))"
                    lines.append("- \(t) \(e.title)")
                }
            }
            if let activity = activitySnapshot {
                lines.append("")
                lines.append("## ActivityLogger Rhythm")
                lines.append("- Active Today: \(TimeInsightsAnalyzer.formatDuration(activity.todayActiveMinutes, language: .en)) · \(activity.operations) ops")
                lines.append("- 7d Focus Blocks: \(activity.focusBlockCount) (\(TimeInsightsAnalyzer.formatDuration(activity.focusMinutes, language: .en)))")
            }
            if let mw = markWriteSnapshot {
                lines.append("")
                lines.append("## MarkWrite Output")
                lines.append("- \(mw.workspaceName) / \(mw.activeDocumentName): +\(mw.todayWordsDelta) words today")
            }
        } else {
            lines.append("# 日报总结（\(dateStr)）")
            lines.append("")
            lines.append("- 待办完成：\(completed.count)/\(todos.count)")
            lines.append("- 今日日程：\(events.count) 项")
            if focusStats.sessions > 0 {
                lines.append("- 专注记录：\(focusStats.sessions) 次（共 \(focusStats.totalMinutes) 分钟）")
            }
            if !completed.isEmpty {
                lines.append("")
                lines.append("## 已完成")
                for item in completed { lines.append("- [x] \(item.title)") }
            }
            if !pending.isEmpty {
                lines.append("")
                lines.append("## 待跟进")
                for item in pending { lines.append("- [ ] \(item.title)") }
            }
            if !events.isEmpty {
                lines.append("")
                lines.append("## 日程回顾")
                for e in events {
                    let t = e.isAllDay ? "全天" : "\(CachedFormatters.hhmm(e.startDate))-\(CachedFormatters.hhmm(e.endDate))"
                    lines.append("- \(t) \(e.title)")
                }
            }
            if let activity = activitySnapshot {
                lines.append("")
                lines.append("## ActivityLogger 今日节奏")
                lines.append("- 今日活跃：\(TimeInsightsAnalyzer.formatDuration(activity.todayActiveMinutes, language: .zh))（\(activity.operations) 次操作）")
                lines.append("- 近 7 天专注块：\(activity.focusBlockCount) 段（共 \(TimeInsightsAnalyzer.formatDuration(activity.focusMinutes, language: .zh))）")
            }
            if let mw = markWriteSnapshot {
                lines.append("")
                lines.append("## MarkWrite 创作产出")
                lines.append("- 当前文稿：\(mw.workspaceName) · \(mw.activeDocumentName)")
                lines.append("- 今日净增字数：+\(mw.todayWordsDelta) 字（全文 \(mw.activeDocumentWords) 字）")
            }
        }
        return lines.joined(separator: "\n")
    }

    static func weeklyMarkdown(
        insights: WeeklyInsights,
        activitySnapshot: ActivityLoggerBridgeSnapshot? = nil,
        markWriteSnapshot: MarkWriteBridgeSnapshot? = nil,
        language: AppLanguage = .zh
    ) -> String {
        var lines: [String] = []
        let rate = Int(insights.completionRate * 100)
        if language.isEnglish {
            lines.append("# Weekly Time & Todo Report")
            lines.append("")
            lines.append("- Meetings: \(TimeInsightsAnalyzer.formatDuration(insights.totalMeetingMinutes, language: .en))")
            lines.append("- Deep Focus: \(TimeInsightsAnalyzer.formatDuration(insights.totalFocusMinutes, language: .en))")
            lines.append("- Todos Completed: \(insights.totalCompletedTodos)/\(insights.totalTodos) (\(rate)%)")
            lines.append("")
            lines.append("| Day | Meetings | Focus | Todos |")
            lines.append("| --- | --- | --- | --- |")
            for day in insights.days {
                lines.append("| \(day.id) (\(day.weekdayLabel)) | \(day.meetingMinutes)m | \(day.focusMinutes)m | \(day.completedTodos)/\(day.totalTodos) |")
            }
            if let activity = activitySnapshot {
                lines.append("")
                lines.append("## ActivityLogger Rhythm")
                lines.append("- 7-Day Active: \(TimeInsightsAnalyzer.formatDuration(activity.total7DayActiveMinutes, language: .en))")
                lines.append("- Focus Blocks: \(activity.focusBlockCount) (\(TimeInsightsAnalyzer.formatDuration(activity.focusMinutes, language: .en)))")
                if !activity.topCategories.isEmpty {
                    let cats = activity.topCategories.prefix(3).map(\.name).joined(separator: ", ")
                    lines.append("- Top Categories: \(cats)")
                }
            }
            if let mw = markWriteSnapshot {
                lines.append("")
                lines.append("## MarkWrite Output")
                lines.append("- Workspace: \(mw.workspaceName) (\(mw.activeDocumentName))")
                lines.append("- Words Delta (\(mw.today)): +\(mw.todayWordsDelta) (Current Doc: \(mw.activeDocumentWords))")
            }
        } else {
            lines.append("# 近 7 天时间与待办周报")
            lines.append("")
            lines.append("- 日程会议总时长：\(TimeInsightsAnalyzer.formatDuration(insights.totalMeetingMinutes, language: .zh))")
            lines.append("- 深度专注总时长：\(TimeInsightsAnalyzer.formatDuration(insights.totalFocusMinutes, language: .zh))")
            lines.append("- 待办完成情况：\(insights.totalCompletedTodos)/\(insights.totalTodos)（完成率 \(rate)%）")
            lines.append("")
            lines.append("| 日期 | 会议 | 专注 | 待办完成 |")
            lines.append("| --- | --- | --- | --- |")
            for day in insights.days {
                lines.append("| \(day.id) (\(day.weekdayLabel)) | \(day.meetingMinutes) 分钟 | \(day.focusMinutes) 分钟 | \(day.completedTodos)/\(day.totalTodos) |")
            }
            if let activity = activitySnapshot {
                lines.append("")
                lines.append("## ActivityLogger 实际节奏")
                lines.append("- 7 天活跃总时长：\(TimeInsightsAnalyzer.formatDuration(activity.total7DayActiveMinutes, language: .zh))")
                lines.append("- 深度专注块：\(activity.focusBlockCount) 段（共 \(TimeInsightsAnalyzer.formatDuration(activity.focusMinutes, language: .zh))）")
                if !activity.topCategories.isEmpty {
                    let cats = activity.topCategories.prefix(3).map(\.name).joined(separator: "、")
                    lines.append("- 高频应用分类：\(cats)")
                }
            }
            if let mw = markWriteSnapshot {
                lines.append("")
                lines.append("## MarkWrite 创作产出")
                lines.append("- 当前工作区：\(mw.workspaceName) · \(mw.activeDocumentName)")
                lines.append("- 今日净增字数（\(mw.today)）：+\(mw.todayWordsDelta) 字（当前文稿共 \(mw.activeDocumentWords) 字）")
            }
        }
        return lines.joined(separator: "\n")
    }
}
