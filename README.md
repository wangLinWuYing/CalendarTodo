# CalendarTodo

<p>
  <strong>轻量、原生的 macOS 14+ 屏幕边缘日程与待办驾驶舱</strong><br />
  <a href="README_EN.md">English</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">下载 Release</a>
</p>

CalendarTodo 是一款基于 SwiftUI 与 AppKit 构建的纯原生 macOS 菜单栏应用，零第三方依赖、100% 本地运行。轻触屏幕边缘或按下全局快捷键即可滑出毛玻璃侧边栏，一站式管理 Apple 日历、双向同步 Apple 提醒事项、会前悬浮强提醒一键入会、专注番茄钟、时间轴排程、交互式桌面小组件与 7 天时间洞察。

## 界面预览

<table>
  <tr>
    <td align="center" width="34%">
      <img src="docs/screenshots/today-light.png" alt="今日侧边栏（浅色）" /><br />
      <sub>今日概览 · 一键入会 · 重复待办</sub>
    </td>
    <td align="center" width="34%">
      <img src="docs/screenshots/timeline-dark.png" alt="深色时间轴与专注番茄钟" /><br />
      <sub>深色模式 · 番茄钟 · 今日时间轴</sub>
    </td>
    <td align="center" width="32%">
      <img src="docs/screenshots/insights.png" alt="7 天时间洞察" /><br />
      <sub>7 天时间洞察 · Markdown 周报</sub>
    </td>
  </tr>
</table>

## 核心特性

### 侧边栏与零摩擦交互
- **屏幕边缘滑出 & Pin 钉住模式**：支持停靠屏幕左/右侧、多显示器定位、自定义悬停延迟、全屏应用防误触；顶栏一键钉住常驻桌面一侧。
- **会前强提醒悬浮条**：距离会议开始前 1 / 2 / 5 分钟在屏幕顶部弹出毛玻璃提醒胶囊，带倒计时与**“立即入会”**按钮，全屏写代码也不会错过会议。
- **全局与面板快捷键**：全局热键（默认 `⌥ Space`，可切 `⌘⇧C` / `⌥C`）；面板内支持 `⌘1/2/3` 切 Tab、`⌘4` 时间洞察、`⌘N` 新建、`⌘F` 搜索、`⌘R` 同步、`⌘,` 设置、`Esc` 收起及触控板横向双指切换。
- **菜单栏实时摘要**：可选仅图标、下一个日程倒计时、今日剩余待办数；开启专注计时时自动切换为实时倒计时。
- **双语 & 外观 & 开机自启**：支持简体中文 / English 实时切换，跟随系统 / 浅色 / 深色三态，`SMAppService` 开机自启动，内置 GitHub Releases 更新检查。

### 日历、提醒事项与高效排程
- **EventKit 实时双向同步**：监听 `EKEventStoreChanged`、休眠唤醒与跨零点刷新；支持按日历开关显示、多提醒事项列表筛选与重复规则（每天 / 工作日 / 每周 / 每月，同步 `EKRecurrenceRule`）。
- **纯本地中文自然语言解析**：
  - 待办：`明天下午3点半 发周报 !高`、`下周一 14:45 评审 !中`
  - 日程：`明天 14:00-15:30 设计评审 @3楼会议室`
- **今日时间轴 & 可折叠迷你月历**：在“今天”页切换 `列表 / 时间轴`（点击空白小时直接新建日程）；在“接下来”页展开迷你月历查看任意日期。
- **日程一键入会 & 逾期一键顺延**：自动识别腾讯会议、飞书会议、Zoom、Google Meet、Teams、钉钉会议、Webex 链接；逾期事项支持一键“顺延今天 / 推迟明天”。
- **语音快速录入**：内置 `SFSpeechRecognizer`（中文）+ `AVAudioEngine` 实时语音转文字。

### 深度生产力与系统集成
- **多时长番茄钟 + 短休 + 专注统计**：支持 `15 / 25 / 45 / 60m` 专注与 `5m` 短休循环，统计每日专注次数与总时长，结束发送系统通知。
- **智能时间块（Time Blocking）**：自动跳过忙碌日程，推荐下一个 15 分钟整点空闲时段（30 / 60 分钟）一键写入 Apple 日历。
- **7 天时间洞察 & Markdown 日/周报**：纯本地统计会议时长、深度专注时长与待办完成率，一键复制 Markdown 日报/周报（可直接贴入 MarkWrite 等编辑器）。
- **交互式桌面小组件 & URL Scheme & 快捷指令**：
  - `CalendarTodoWidget` 支持在桌面小组件直接点击勾选完成待办。
  - 注册 `calendartodo://`（`today` / `upcoming` / `todos` / `insights` / `settings` / `add?title=...` / `focus?id=...`）与 `AppIntents` 快捷指令。

## 安装与构建

### 方式一：下载预编译版本

前往 [GitHub Releases](https://github.com/wangLinWuYing/CalendarTodo/releases) 下载 `.dmg` 或 `.zip`，将 `CalendarTodo.app` 拖入 `/Applications`。

> 首次打开若提示未识别开发者，可执行 `xattr -dr com.apple.quarantine /Applications/CalendarTodo.app`。

### 方式二：Homebrew Cask

```bash
brew tap wangLinWuYing/tap
brew install --cask calendartodo
```

### 方式三：从源码构建

```bash
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo

xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## License

[MIT](LICENSE)
