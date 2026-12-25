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
    @State private var exportError = ""

    private var lang: AppLanguage { settings.language }

    private var insights: WeeklyInsights {
        TimeInsightsAnalyzer.weeklySummary(
            events: vm.visibleCalendarEvents,
            todos: vm.todos,
            focusDailyStats: focusTimer.dailyStats,
            language: lang
        )
    }

    private var activitySnapshot: ActivityLoggerBridgeSnapshot? {
        previewActivitySnapshot ?? SuiteBridge.loadActivityLoggerSnapshot()
    }

    private var markWriteSnapshot: MarkWriteBridgeSnapshot? {
        SuiteBridge.loadMarkWriteSnapshot()
    }

    private var maxMinutes: Int {
        max(60, insights.days.map { $0.meetingMinutes + $0.focusMinutes }.max() ?? 60)
    }

    var body: some View {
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

            HStack(spacing: 8) {
                kpiCard(
                    title: L10n.t("会议时长", "Meetings", language: lang),
                    value: TimeInsightsAnalyzer.formatDuration(insights.totalMeetingMinutes, language: lang),
                    color: .blue,
                    icon: "video.fill"
                )
                kpiCard(
                    title: L10n.t("深度专注", "Focus", language: lang),
                    value: TimeInsightsAnalyzer.formatDuration(insights.totalFocusMinutes, language: lang),
                    color: .orange,
                    icon: "timer"
                )
                kpiCard(
                    title: L10n.t("待办完成率", "Done Rate", language: lang),
                    value: "\(Int(insights.completionRate * 100))%",
                    color: .green,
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
                        legendDot(color: .blue, text: L10n.t("日程", "Events", language: lang))
                        legendDot(color: .orange, text: L10n.t("专注", "Focus", language: lang))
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
                                        .fill(Color.orange)
                                        .frame(height: max(4, focusH))
                                }
                                if day.meetingMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.blue)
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
                                .foregroundColor(day.completedTodos > 0 ? .green : .secondary.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))

            if let activity = activitySnapshot {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.indigo)
                        Text(L10n.t("ActivityLogger 实际投入联动", "ActivityLogger Live Overlay", language: lang))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.indigo)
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
                                .foregroundColor(.indigo)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.indigo.opacity(0.12), in: Capsule())
                        }
                    }
                }
                .padding(11)
                .background(Color.indigo.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            }

            if let mw = markWriteSnapshot {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.teal)
                    Text("\(mw.workspaceName) · \(mw.activeDocumentName)")
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    Text("+\(mw.todayWordsDelta) 字")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.teal)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.teal.opacity(0.12), in: Capsule())
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Color.teal.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            }

            if !exportError.isEmpty {
                Text(exportError).font(.system(size: 10)).foregroundColor(.red)
            }

            HStack(spacing: 8) {
                Button(action: copyWeeklyMarkdown) {
                    Label(
                        copiedWeekly ? L10n.t("已复制周报", "Copied!", language: lang) : L10n.t("复制周报 MD", "Copy Weekly", language: lang),
                        systemImage: copiedWeekly ? "checkmark" : "doc.on.doc"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(copiedWeekly ? .green : .accentColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background((copiedWeekly ? Color.green : Color.accentColor).opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button(action: exportToMarkWrite) {
                    Label(
                        exportedMarkWrite ? L10n.t("已写入 MarkWrite", "Saved to MarkWrite", language: lang) : L10n.t("导出到 MarkWrite", "Export MarkWrite", language: lang),
                        systemImage: exportedMarkWrite ? "checkmark" : "square.and.arrow.up"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(exportedMarkWrite ? Color.green : Color.accentColor, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(width: 356)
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
            insights: insights,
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

    private func exportToMarkWrite() {
        exportError = ""
        let md = ReportExporter.weeklyMarkdown(
            insights: insights,
            activitySnapshot: activitySnapshot,
            markWriteSnapshot: markWriteSnapshot,
            language: lang
        )
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let name = "CalendarTodo-周报-\(df.string(from: Date())).md"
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
