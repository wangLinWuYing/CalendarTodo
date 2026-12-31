import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @Binding var isPresented: Bool
    @StateObject private var updateChecker = UpdateChecker()
    @State private var resolvedSuiteApps: [String: (url: URL, icon: NSImage)] = [:]
    @State private var countdowns: [CountdownEvent] = CountdownEvent.load()
    @State private var newCountdownTitle: String = ""
    @State private var newCountdownDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("偏好设置")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    settingsGroup(L10n.t("外观与语言", "Appearance & Language", language: settings.language)) {
                        Picker("外观", selection: $settings.appearanceMode) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.label).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        HStack {
                            Text(L10n.t("界面语言", "Language", language: settings.language))
                                .font(.system(size: 12)).foregroundColor(.secondary)
                            Spacer()
                            Picker("", selection: $settings.language) {
                                ForEach(AppLanguage.allCases) { lang in
                                    Text(lang.displayLabel).tag(lang)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 140)
                        }

                        Toggle("月历显示农历与法定节假日「休/班」", isOn: $settings.showChineseCalendar)
                            .font(.system(size: 12))
                    }

                    settingsGroup("倒数日 / 纪念日（同步至素瓷日签小组件）") {
                        HStack(spacing: 6) {
                            TextField("如：考研 / 交稿截止 / 发薪日", text: $newCountdownTitle)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12))
                            DatePicker("", selection: $newCountdownDate, displayedComponents: .date)
                                .labelsHidden()
                                .datePickerStyle(.compact)
                            Button("添加") {
                                let t = newCountdownTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !t.isEmpty else { return }
                                countdowns.append(CountdownEvent(title: t, targetDate: newCountdownDate))
                                countdowns.sort { $0.targetDate < $1.targetDate }
                                CountdownEvent.save(countdowns)
                                newCountdownTitle = ""
                            }
                            .controlSize(.small)
                            .disabled(newCountdownTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        if countdowns.isEmpty {
                            Text("未添加自定义倒数日时，素瓷日签将自动显示下一个中国传统节日倒数。")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        } else {
                            ForEach(countdowns) { item in
                                HStack(spacing: 6) {
                                    Text(item.title).font(.system(size: 12, weight: .medium))
                                    Spacer()
                                    if let label = CountdownEvent.nextCountdownLabel(events: [item]) {
                                        Text(label)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(red: 0.875, green: 0.420, blue: 0.153))
                                    }
                                    Button {
                                        countdowns.removeAll { $0.id == item.id }
                                        CountdownEvent.save(countdowns)
                                    } label: {
                                        Image(systemName: "trash").font(.system(size: 10.5)).foregroundColor(.secondary)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }

                    settingsGroup("窗口形态与屏幕边缘") {
                        Picker("", selection: $settings.windowStyle) {
                            ForEach(WindowPresentationStyle.allCases) { style in
                                Text(style.label).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        if settings.windowStyle == .edgeSidebar {
                            Toggle("启用边缘悬停滑出", isOn: $settings.edgeTriggerEnabled)
                                .font(.system(size: 13))

                            HStack {
                                Text("停靠边缘").font(.system(size: 12)).foregroundColor(.secondary)
                                Spacer()
                                Picker("", selection: $settings.panelEdge) {
                                    ForEach(PanelEdge.allCases) { edge in
                                        Text(edge.label).tag(edge)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(width: 150)
                            }
                            .disabled(!settings.edgeTriggerEnabled)

                            HStack {
                                Text("悬停触发延迟").font(.system(size: 12)).foregroundColor(.secondary)
                                Spacer()
                                Picker("", selection: $settings.edgeHoverDelayMs) {
                                    Text("即时").tag(0.0)
                                    Text("150ms").tag(150.0)
                                    Text("300ms").tag(300.0)
                                }
                                .pickerStyle(.segmented)
                                .frame(width: 165)
                            }
                            .disabled(!settings.edgeTriggerEnabled)

                            Toggle("全屏应用时暂停边缘触发", isOn: $settings.pauseEdgeInFullscreen)
                                .font(.system(size: 13))
                                .disabled(!settings.edgeTriggerEnabled)
                        }
                    }

                    settingsGroup("快捷键与菜单栏") {
                        HStack {
                            Text("全局唤出快捷键").font(.system(size: 12)).foregroundColor(.secondary)
                            Spacer()
                            Picker("", selection: $settings.hotKeyPreset) {
                                ForEach(HotKeyPreset.allCases) { preset in
                                    Text(preset.label).tag(preset)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 120)
                        }

                        HStack {
                            Text("菜单栏显示").font(.system(size: 12)).foregroundColor(.secondary)
                            Spacer()
                            Picker("", selection: $settings.menuBarDisplayMode) {
                                ForEach(MenuBarDisplayMode.allCases) { mode in
                                    Text(mode.label).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 120)
                        }
                    }

                    settingsGroup("会前强提醒与专注") {
                        Toggle("会议开始前弹出悬浮提醒", isOn: $settings.meetingAlertEnabled)
                            .font(.system(size: 13))

                        HStack {
                            Text("提前提醒").font(.system(size: 12)).foregroundColor(.secondary)
                            Spacer()
                            Picker("", selection: $settings.meetingAlertLeadMinutes) {
                                Text("1 分钟").tag(1)
                                Text("2 分钟").tag(2)
                                Text("5 分钟").tag(5)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 165)
                        }
                        .disabled(!settings.meetingAlertEnabled)

                        Toggle("仅对含会议链接的日程弹强提醒", isOn: $settings.meetingAlertOnlyWithLink)
                            .font(.system(size: 12))
                            .disabled(!settings.meetingAlertEnabled)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("自定义会议域名（逗号分隔）")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            TextField("例如：meet.company.com, vc.corp.net", text: $settings.customMeetingDomains)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12))
                                .padding(7)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                        }

                        HStack {
                            Text("默认专注时长").font(.system(size: 12)).foregroundColor(.secondary)
                            Spacer()
                            Picker("", selection: $settings.defaultFocusMinutes) {
                                Text("15m").tag(15)
                                Text("25m").tag(25)
                                Text("45m").tag(45)
                                Text("60m").tag(60)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 175)
                        }

                        HStack {
                            Text("专注氛围音").font(.system(size: 12)).foregroundColor(.secondary)
                            Spacer()
                            Picker("", selection: $settings.ambientSoundProfile) {
                                ForEach(AmbientSoundProfile.allCases) { profile in
                                    Text(settings.language.isEnglish ? profile.englishLabel : profile.label).tag(profile)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 175)
                        }
                    }

                    settingsGroup("世界时钟（多时区协作）") {
                        Toggle("在「接下来」顶部显示世界时钟", isOn: $settings.worldClockEnabled)
                            .font(.system(size: 12))

                        if settings.worldClockEnabled {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 6)], spacing: 6) {
                                ForEach(WorldClockFormatter.availableCities, id: \.id) { city in
                                    let selected = settings.worldClockTimeZoneIDs.contains(city.id)
                                    Button(action: { settings.toggleWorldClockCity(city.id) }) {
                                        Text(settings.language.isEnglish ? city.en : city.zh)
                                            .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                            .foregroundColor(selected ? .white : .secondary)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 5)
                                            .background(selected ? Color.accentColor : Color.primary.opacity(0.06), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    settingsGroup("素序 · SuSuite 生态协同") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                suiteMemberTile(scheme: "suworkbench", name: "工作台", symbol: "square.grid.2x2")
                                suiteMemberTile(scheme: "clipstack", name: "ClipStack", symbol: "doc.on.clipboard")
                                suiteMemberTile(scheme: "calendartodo", name: "CalendarTodo", symbol: "calendar", isSelf: true)
                                suiteMemberTile(scheme: "markwrite", name: "MarkWrite", symbol: "doc.text")
                                suiteMemberTile(scheme: "activitylogger", name: "素时账本", symbol: "chart.bar.xaxis")
                            }

                            Toggle("同步素序外观模式（跟随系统 / 浅色 / 深色）", isOn: $settings.syncSuiteAppearance)
                                .font(.system(size: 11.5))

                            VStack(alignment: .leading, spacing: 5) {
                                Text("MarkWrite 周报导出目录")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                HStack(spacing: 6) {
                                    TextField("~/Documents/MarkWrite", text: $settings.markWriteExportFolder)
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 11, design: .monospaced))
                                        .padding(7)
                                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                                    Button("更改…") {
                                        pickMarkWriteFolder()
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.accentColor)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }

                            Text("专注番茄钟、会前提醒与周报导出将自动与已安装的素序应用本地协同。")
                                .font(.system(size: 10.5))
                                .foregroundColor(.secondary)
                        }
                    }

                    settingsGroup("系统") {
                        Toggle("开机自动启动", isOn: Binding(
                            get: { settings.launchAtLogin },
                            set: { settings.setLaunchAtLogin($0) }
                        ))
                        .font(.system(size: 13))

                        if !settings.launchAtLoginError.isEmpty {
                            Text(settings.launchAtLoginError)
                                .font(.system(size: 11))
                                .foregroundColor(.red)
                        }
                    }

                    if !vm.availableCalendars.isEmpty {
                        settingsGroup("显示的日历") {
                            ForEach(vm.availableCalendars) { cal in
                                Toggle(cal.title, isOn: Binding(
                                    get: { settings.isCalendarVisible(cal.id) },
                                    set: { visible in
                                        if visible {
                                            settings.hiddenCalendarIDs.remove(cal.id)
                                        } else {
                                            settings.hiddenCalendarIDs.insert(cal.id)
                                        }
                                    }
                                ))
                                .font(.system(size: 12))
                            }
                        }
                    }

                    settingsGroup("面板内快捷键") {
                        VStack(alignment: .leading, spacing: 5) {
                            shortcutRow("⌘ 1 / 2 / 3", "切换 今天 / 接下来 / 待办")
                            shortcutRow("⌘ 4", "打开 7 天时间洞察")
                            shortcutRow("⌘ K", "快捷命令面板")
                            shortcutRow("⌘ N", "新建待办")
                            shortcutRow("⌘ F", "搜索待办")
                            shortcutRow("⌘ R", "立即同步日历与提醒事项")
                            shortcutRow("⌘ ,", "打开偏好设置")
                            shortcutRow("Esc", "收起侧边栏")
                        }
                    }

                    settingsGroup("关于与更新") {
                        HStack {
                            Text("CalendarTodo v\(updateChecker.currentVersion)")
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            Button(action: { updateChecker.checkForUpdates() }) {
                                Text(updateChecker.state == .checking ? "检查中…" : "检查更新")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.accentColor)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(updateChecker.state == .checking)
                        }

                        switch updateChecker.state {
                        case .idle, .checking:
                            EmptyView()
                        case .upToDate(let current):
                            Text("已是最新版本（v\(current)）")
                                .font(.system(size: 11))
                                .foregroundColor(.green)
                        case .available(let version, let url):
                            HStack {
                                Text("发现新版本 v\(version)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.accentColor)
                                Spacer()
                                Button("前往下载") {
                                    NSWorkspace.shared.open(url)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.accentColor, in: Capsule())
                            }
                        case .failed(let msg):
                            Text(msg)
                                .font(.system(size: 11))
                                .foregroundColor(.red)
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 332, height: 470)
        .onAppear {
            settings.refreshLaunchAtLoginStatus()
            refreshResolvedSuiteApps()
        }
    }

    private func refreshResolvedSuiteApps() {
        var next: [String: (url: URL, icon: NSImage)] = [:]
        for scheme in ["suworkbench", "clipstack", "calendartodo", "markwrite", "activitylogger"] {
            if let url = URL(string: "\(scheme)://").flatMap({ NSWorkspace.shared.urlForApplication(toOpen: $0) }) {
                next[scheme] = (url, NSWorkspace.shared.icon(forFile: url.path))
            }
        }
        if next["suworkbench"] == nil {
            let fallback = URL(fileURLWithPath: "/Applications/Personal Workbench.app")
            if FileManager.default.fileExists(atPath: fallback.path) {
                next["suworkbench"] = (fallback, NSWorkspace.shared.icon(forFile: fallback.path))
            }
        }
        resolvedSuiteApps = next
    }

    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func shortcutRow(_ keys: String, _ desc: String) -> some View {
        HStack {
            Text(desc).font(.system(size: 12)).foregroundColor(.secondary)
            Spacer()
            Text(keys)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
        }
    }

    private func mineralColor(for scheme: String) -> Color {
        switch scheme {
        case "clipstack": return Color(red: 0.114, green: 0.435, blue: 0.886)
        case "calendartodo": return Color(red: 0.875, green: 0.420, blue: 0.153)
        case "markwrite": return Color(red: 0.784, green: 0.235, blue: 0.180)
        case "activitylogger": return Color(red: 0.118, green: 0.549, blue: 0.463)
        default: return .accentColor
        }
    }

    private func suiteMemberTile(scheme: String, name: String, symbol: String, isSelf: Bool = false) -> some View {
        let resolved = resolvedSuiteApps[scheme]
        let installed = isSelf || resolved != nil
        let dotColor = mineralColor(for: scheme)
        return Button {
            if let url = resolved?.url, !isSelf {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            } else if !installed, let portal = URL(string: "https://wanglinwuying.github.io/SuSuite/") {
                NSWorkspace.shared.open(portal)
            }
        } label: {
            VStack(spacing: 4) {
                if let icon = resolved?.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 22, height: 22)
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 22, height: 22)
                }
                Text(name)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(installed ? .primary : .secondary)
                    .lineLimit(1)
                Circle()
                    .fill(installed ? dotColor : Color.secondary.opacity(0.3))
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .padding(.horizontal, 2)
            .background(
                isSelf ? dotColor.opacity(0.09) : Color.primary.opacity(0.035),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(isSelf ? dotColor.opacity(0.30) : Color.primary.opacity(0.07), lineWidth: isSelf ? 0.8 : 0.5)
            )
        }
        .buttonStyle(.plain)
        .help(isSelf ? "当前应用" : (installed ? "打开 \(name)" : "前往 素序 · SuSuite 了解 \(name)"))
    }

    private func pickMarkWriteFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        if panel.runModal() == .OK, let url = panel.url {
            settings.markWriteExportFolder = url.path
        }
    }
}
