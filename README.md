# CalendarTodo

<p>
  <strong>轻量、原生的 macOS 14+ 屏幕边缘日程与待办侧边栏</strong><br />
  <a href="README_EN.md">English</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">下载 Release</a>
</p>

CalendarTodo 是一款基于 SwiftUI 与 AppKit 构建的纯原生 macOS 菜单栏应用，零第三方依赖、纯本地运行。鼠标轻触屏幕边缘或按下全局快捷键即可滑出毛玻璃侧边栏，一站式查看系统日历、双向同步 Apple 提醒事项、自然语言录入待办、一键入会、专注番茄钟与桌面小组件。

## 核心特性

### 侧边栏与交互体验
- **屏幕边缘自动滑出 & 多显示器适配**：支持停靠屏幕右侧或左侧、自定义悬停触发延迟、全屏应用自动防误触。
- **全局与面板快捷键**：全局热键（默认 `⌥ Space`，可在偏好设置切换 `⌘⇧C` / `⌥C`）随时唤出；面板内支持 `⌘1/2/3` 切 Tab、`⌘N` 新建、`⌘F` 搜索、`⌘R` 刷新、`⌘,` 设置、`Esc` 收起，以及触控板横向双指滑动切换。
- **菜单栏实时摘要**：可选仅显示图标、下一个日程倒计时（如 `15m 产品周会`）、今日剩余待办数，开启专注计时时自动切换为实时倒计时。
- **外观与开机自启**：支持跟随系统 / 浅色 / 深色三态切换，原生 `SMAppService` 开机自动启动。

### 日历、提醒事项与高效录入
- **EventKit 实时双向同步**：自动监听 `EKEventStoreChanged`、休眠唤醒与跨零点刷新；支持在偏好设置按日历显示/隐藏，支持多提醒事项列表筛选与指定列表新建。
- **中文自然语言解析（纯本地）**：在语音/快速输入或新建弹窗中输入 `明天下午3点半 发周报 !高`、`下周一 14:45 评审 !中`，自动识别时间与优先级。
- **日程详情展开 & 一键入会**：自动识别腾讯会议、飞书会议、Zoom、Google Meet、Teams、钉钉会议、Webex 链接，提供一键入会与生成跟进待办。
- **可折叠迷你月历**：在“接下来”页随时展开月历查看任意日期安排并直接添加当日待办。
- **语音快速录入**：内置 `SFSpeechRecognizer`（中文）+ `AVAudioEngine` 实时语音转文字。

### 深度生产力与系统集成
- **待办一键专注（番茄钟）**：悬停待办一键启动 25 分钟专注，顶栏实时进度条 + 菜单栏倒计时 + 结束系统通知提醒。
- **待办时间块（Time Blocking）**：智能查找下一个不冲突的 15 分钟整点空闲时段，一键写入 Apple 日历（30 / 60 分钟）。
- **macOS 桌面小组件（WidgetKit）**：提供小号 / 中号桌面小组件实时呈现今日日程与待办进度。
- **快捷指令 & Spotlight（AppIntents）**：支持通过系统快捷指令快速自然语言添待办、查询今日安排概览。

## 系统要求

- macOS 14.0 (Sonoma) 及以上
- 按需授予：日历、提醒事项、麦克风与语音识别（可选）、通知（可选）

## 安装与构建

### 方式一：下载预编译版本

前往 [GitHub Releases](https://github.com/wangLinWuYing/CalendarTodo/releases) 下载 `.dmg` 或 `.zip`，将 `CalendarTodo.app` 拖入 `/Applications`。

> 若首次打开提示来自未识别开发者，可在“系统设置 → 隐私与安全性”中允许打开，或执行 `xattr -dr com.apple.quarantine /Applications/CalendarTodo.app`。

### 方式二：Homebrew Cask

```bash
brew tap wangLinWuYing/tap
brew install --cask calendartodo
```

### 方式三：从源码构建

```bash
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo

# 运行单元测试
xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO

# 构建 Release 版本
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## 项目结构

```text
CalendarTodo/
├── CalendarTodo/
│   ├── CalendarTodoApp.swift        # App 入口
│   ├── AppDelegate.swift            # 菜单栏摘要、全局热键与生命周期
│   ├── EdgePanelController.swift    # 左/右侧悬浮面板、多屏与全屏防误触
│   ├── ContentView.swift            # 主框架、快捷键监听与专注倒计时条
│   ├── Resources/AppIcon.icns       # 原生 macOS 应用图标
│   ├── Models/
│   │   ├── TodoItem.swift           # TodoItem / CalendarEvent / 列表模型
│   │   ├── AppSettings.swift        # 偏好设置、SMAppService 与菜单栏摘要格式化
│   │   └── WidgetSnapshot.swift     # WidgetKit 本地共享快照
│   ├── Services/
│   │   ├── HotKeyManager.swift      # Carbon 全局快捷键管理
│   │   ├── NaturalLanguageParser.swift # 中文自然语言时间/优先级解析
│   │   ├── MeetingLinkExtractor.swift  # 会议链接自动识别
│   │   ├── FocusTimerManager.swift  # 专注番茄钟与完成通知
│   │   ├── TimeBlockPlanner.swift   # 智能空闲时间块规划
│   │   └── CalendarTodoIntents.swift # AppIntents 快捷指令集成
│   ├── ViewModels/
│   │   └── AppViewModel.swift       # EventKit 实时同步、时间块写入与持久化
│   └── Views/
│       ├── TodayTabView.swift       # 今日概览页
│       ├── UpcomingTabView.swift    # 未来 7 天与可折叠迷你月历
│       ├── MiniCalendarView.swift   # 紧凑月历组件
│       ├── TodosTabView.swift       # 待办筛选、多列表与搜索页
│       ├── SharedComponents.swift   # 日程入会卡片、待办行与时间块弹窗
│       ├── AddTodoView.swift        # 新建 / 编辑待办弹窗
│       ├── VoiceView.swift          # 语音快速添加浮层
│       └── SettingsView.swift       # 偏好设置弹窗
├── CalendarTodoWidget/              # macOS WidgetKit 桌面小组件扩展
├── CalendarTodoTests/               # 单元测试
└── .github/workflows/
    ├── ci.yml                       # macOS 自动单测与 Release 构建校验
    └── release.yml                  # Tag 自动打包 ZIP / DMG、发布 Release 与更新 Homebrew Tap
```

## License

[MIT](LICENSE)
