import AppKit
import SwiftUI

struct InsightsView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var focusTimer: FocusTimerManager
    @Binding var isPresented: Bool
    var previewActivitySnapshot: ActivityLoggerBridgeSnapshot? = nil

    @State private var copiedWeekly = false
    @State private var exportedMarkWrite = false
    @State private var exportedDailyNote = false
    @State private var exportError = ""
    @State private var cachedInsights: WeeklyInsights?
    @State private var loadedActivitySnapshot: ActivityLoggerBridgeSnapshot?
    @State private var loadedMarkWriteSnapshot: MarkWriteBridgeSnapshot?

    private static let amberPersimmon = Color(red: 0.875, green: 0.420, blue: 0.153)
    private static let pineJade = Color(red: 0.118, green: 0.549, blue: 0.463)
    private static let vermilion = Color(red: 0.784, green: 0.235, blue: 0.180)
    private static let ultramarine = Color(red: 0.114, green: 0.435, blue: 0.886)

    private var lang: AppLanguage { settings.language }

    private var currentInsights: WeeklyInsights {
        cachedInsights ?? TimeInsightsAnalyzer.weeklySummary(
            events: vm.visibleCalendarEvents,
            todos: vm.todos,
            focusDailyStats: focusTimer.dailyStats,
            language: lang
        )
    }

    private var activitySnapshot: ActivityLoggerBridgeSnapshot? {
        previewActivitySnapshot ?? loadedActivitySnapshot
    }

    private var markWriteSnapshot: MarkWriteBridgeSnapshot? {
        loadedMarkWriteSnapshot
    }

    private var refreshKey: String {
        "\(vm.calendarEvents.count)-\(vm.todos.count)-\(focusTimer.dailyStats.count)-\(lang.rawValue)-\(settings.hiddenCalendarIDs.count)"
    }

    var body: some View {
        let insights = currentInsights
        let maxMinutes = max(60, insights.days.map { $0.meetingMinutes + $0.focusMinutes }.max() ?? 60)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("近 7 天时间洞察", "7-Day Time Insights", language: lang))
                        .font(.system(size: 16, weight: .semibold))
                    Text(L10n.t("纯本地计算，会议 vs 深度专注与待办完成趋势", "100% local analytics of meetings, focus & todos", language: lang))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        kpiCard(
                            title: L10n.t("会议时长", "Meetings", language: lang),
                            value: TimeInsightsAnalyzer.formatDuration(insights.totalMeetingMinutes, language: lang),
                            color: Self.ultramarine,
                            icon: "video.fill"
                        )
                        kpiCard(
                            title: L10n.t("深度专注", "Focus", language: lang),
                            value: TimeInsightsAnalyzer.formatDuration(insights.totalFocusMinutes, language: lang),
                            color: Self.amberPersimmon,
                            icon: "timer"
                        )
                        kpiCard(
                            title: L10n.t("待办完成率", "Done Rate", language: lang),
                            value: "\(Int(insights.completionRate * 100))%",
                            color: Self.pineJade,
                            icon: "checkmark.circle.fill"
                        )
                    }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.t("每日时间分布", "Daily Time Breakdown", language: lang))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    HStack(spacing: 10) {
                        legendDot(color: Self.ultramarine, text: L10n.t("日程", "Events", language: lang))
                        legendDot(color: Self.amberPersimmon, text: L10n.t("专注", "Focus", language: lang))
                    }
                }

                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(insights.days) { day in
                        VStack(spacing: 5) {
                            let meetingH = CGFloat(day.meetingMinutes) / CGFloat(maxMinutes) * 84
                            let focusH = CGFloat(day.focusMinutes) / CGFloat(maxMinutes) * 84
                            VStack(spacing: 2) {
                                Spacer(minLength: 0)
                                if day.focusMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Self.amberPersimmon)
                                        .frame(height: max(4, focusH))
                                }
                                if day.meetingMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Self.ultramarine)
                                        .frame(height: max(4, meetingH))
                                }
                                if day.meetingMinutes == 0 && day.focusMinutes == 0 {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color.primary.opacity(0.08))
                                        .frame(height: 4)
                                }
                            }
                            .frame(height: 88)

                            Text(day.weekdayLabel)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.secondary)

                            Text("\(day.completedTodos)/\(day.totalTodos)")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundColor(day.completedTodos > 0 ? Self.pineJade : .secondary.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))

            if let activity = activitySnapshot {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Self.pineJade)
                        Text(L10n.t("ActivityLogger 实际节奏对照", "ActivityLogger Live Rhythm", language: lang))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Self.pineJade)
                        Spacer()
                        Text(L10n.t(
                            "7 天活跃 \(TimeInsightsAnalyzer.formatDuration(activity.total7DayActiveMinutes, language: lang))",
                            "7d active \(TimeInsightsAnalyzer.formatDuration(activity.total7DayActiveMinutes, language: lang))",
                            language: lang
                        ))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                    }

                    HStack(spacing: 6) {
                        Text(L10n.t(
                            "深度块 \(activity.focusBlockCount) 次 · \(TimeInsightsAnalyzer.formatDuration(activity.focusMinutes, language: lang))",
                            "\(activity.focusBlockCount) focus blocks · \(TimeInsightsAnalyzer.formatDuration(activity.focusMinutes, language: lang))",
                            language: lang
                        ))
                        .font(.system(size: 11))
                        .foregroundColor(.primary.opacity(0.85))
                        Spacer()
                        ForEach(activity.topCategories.prefix(2), id: \.name) { cat in
                            Text(cat.name)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(Self.pineJade)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Self.pineJade.opacity(0.12), in: Capsule())
                        }
                    }

                    if let hourly = activity.hourlyActiveMinutes, hourly.count == 24, let peak = hourly.max(), peak > 0 {
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(0..<24, id: \.self) { h in
                                let ratio = CGFloat(hourly[h]) / CGFloat(peak)
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(hourly[h] > 0 ? Self.pineJade.opacity(0.28 + 0.72 * ratio) : Color.primary.opacity(0.06))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: max(2, ratio * 18))
                            }
                        }
                        .frame(height: 18)
                        .help(L10n.t("24 小时实际活跃分布（来自 ActivityLogger 脱敏快照）", "24h actual active rhythm from ActivityLogger", language: lang))
                    }
                }
                .padding(11)
                .background(Self.pineJade.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            }

            if let mw = markWriteSnapshot {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Self.vermilion)
                    Text("\(mw.workspaceName) · \(mw.activeDocumentName)")
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    Text("+\(mw.todayWordsDelta) 字")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(Self.vermilion)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Self.vermilion.opacity(0.12), in: Capsule())
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Self.vermilion.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            }

            if !exportError.isEmpty {
                Text(exportError).font(.system(size: 10)).foregroundColor(.red)
            }
                }
            }
            .frame(maxHeight: 440)

            HStack(spacing: 7) {
                Button(action: copyWeeklyMarkdown) {
                    Label(
                        copiedWeekly ? L10n.t("已复制", "Copied", language: lang) : L10n.t("复制周报", "Copy", language: lang),
                        systemImage: copiedWeekly ? "checkmark" : "doc.on.doc"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(copiedWeekly ? Self.pineJade : Self.amberPersimmon)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background((copiedWeekly ? Self.pineJade : Self.amberPersimmon).opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button(action: exportDailyNoteToMarkWrite) {
                    Label(
                        exportedDailyNote ? L10n.t("已打开", "Opened", language: lang) : L10n.t("今日手记", "Daily Note", language: lang),
                        systemImage: exportedDailyNote ? "checkmark" : "sun.horizon.fill"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(exportedDailyNote ? Self.pineJade : Self.vermilion)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background((exportedDailyNote ? Self.pineJade : Self.vermilion).opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button(action: exportToMarkWrite) {
                    Label(
                        exportedMarkWrite ? L10n.t("已打开", "Opened", language: lang) : L10n.t("导出周报", "Weekly MD", language: lang),
                        systemImage: exportedMarkWrite ? "checkmark" : "square.and.arrow.up"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(exportedMarkWrite ? Self.pineJade : Self.amberPersimmon, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(width: 356)
        .task(id: refreshKey) {
            cachedInsights = TimeInsightsAnalyzer.weeklySummary(
                events: vm.visibleCalendarEvents,
                todos: vm.todos,
                focusDailyStats: focusTimer.dailyStats,
                language: lang
            )
            let (act, mw) = await Task.detached(priority: .utility) {
                (SuiteBridge.loadActivityLoggerSnapshot(), SuiteBridge.loadMarkWriteSnapshot())
            }.value
            loadedActivitySnapshot = act
            loadedMarkWriteSnapshot = mw
        }
    }

    private func kpiCard(title: String, value: String, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(color)
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(.system(size: 10)).foregroundColor(.secondary)
        }
    }

    private func copyWeeklyMarkdown() {
        let md = ReportExporter.weeklyMarkdown(
            insights: currentInsights,
            activitySnapshot: activitySnapshot,
            markWriteSnapshot: markWriteSnapshot,
            language: lang
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        withAnimation { copiedWeekly = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation { copiedWeekly = false }
        }
    }

    private func exportDailyNoteToMarkWrite() {
        exportError = ""
        let md = ReportExporter.dailyMarkdown(
            date: Date(),
            events: vm.eventsToday(),
            todos: vm.todosToday(),
            focusStats: focusTimer.todayStats,
            activitySnapshot: activitySnapshot,
            markWriteSnapshot: markWriteSnapshot,
            language: lang
        )
        let name = "\(CachedFormatters.dayKey(Date()))-今日手记.md"
        do {
            let savedURL = try SuiteBridge.exportMarkdown(content: md, fileName: name, toFolder: settings.markWriteExportFolder)
            SuiteBridge.openInMarkWrite(savedURL)
            withAnimation { exportedDailyNote = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation { exportedDailyNote = false }
            }
        } catch {
            exportError = "导出失败：\(error.localizedDescription)"
        }
    }

    private func exportToMarkWrite() {
        exportError = ""
        let md = ReportExporter.weeklyMarkdown(
            insights: currentInsights,
            activitySnapshot: activitySnapshot,
            markWriteSnapshot: markWriteSnapshot,
            language: lang
        )
        let name = "CalendarTodo-周报-\(CachedFormatters.dayKey(Date())).md"
        do {
            let savedURL = try SuiteBridge.exportMarkdown(content: md, fileName: name, toFolder: settings.markWriteExportFolder)
            SuiteBridge.openInMarkWrite(savedURL)
            withAnimation { exportedMarkWrite = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation { exportedMarkWrite = false }
            }
        } catch {
            exportError = "导出失败：\(error.localizedDescription)"
        }
    }
}
