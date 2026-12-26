import Foundation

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
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let dateStr = df.string(from: date)

        let tf = DateFormatter()
        tf.dateFormat = "HH:mm"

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
                    let t = e.isAllDay ? "All-day" : "\(tf.string(from: e.startDate))-\(tf.string(from: e.endDate))"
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
                    let t = e.isAllDay ? "全天" : "\(tf.string(from: e.startDate))-\(tf.string(from: e.endDate))"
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
