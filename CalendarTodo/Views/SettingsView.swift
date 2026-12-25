import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @Binding var isPresented: Bool
    @StateObject private var updateChecker = UpdateChecker()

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

                    settingsGroup("效率全家桶联动") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("MarkWrite 周报导出目录")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            HStack(spacing: 6) {
                                TextField("~/Documents/MarkWrite", text: $settings.markWriteExportFolder)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 11, design: .monospaced))
                                    .padding(7)
                                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                                Button("选择") {
                                    pickMarkWriteFolder()
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.accentColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                            }

                            HStack(spacing: 6) {
                                suiteStatusPill("ActivityLogger", connected: SuiteBridge.loadActivityLoggerSnapshot() != nil || SuiteBridge.isSchemeInstalled("activitylogger"))
                                suiteStatusPill("ClipStack", connected: FileManager.default.fileExists(atPath: SuiteBridge.defaultClipStackURL.path) || SuiteBridge.isSchemeInstalled("clipstack"))
                                suiteStatusPill("墨写", connected: SuiteBridge.loadMarkWriteSnapshot() != nil || SuiteBridge.isSchemeInstalled("markwrite"))
                            }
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
                                    set: { _ in settings.toggleCalendarVisibility(cal.id) }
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
                                    .foregroundColor(.blue)
                                Spacer()
                                Button("前往下载") {
                                    NSWorkspace.shared.open(url)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.blue, in: Capsule())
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
        .onAppear { settings.refreshLaunchAtLoginStatus() }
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

    private func suiteStatusPill(_ name: String, connected: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(connected ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 6, height: 6)
            Text(connected ? "\(name) 已联动" : "\(name) 未检测到快照")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(connected ? .primary : .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.05), in: Capsule())
    }

    private func pickMarkWriteFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            settings.markWriteExportFolder = url.path
        }
    }
}
