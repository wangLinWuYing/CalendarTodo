# CalendarTodo

<p>
  <strong>轻量、原生的 macOS 14+ 屏幕边缘日程与待办侧边栏</strong><br />
  <a href="README_EN.md">English</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">下载 Release</a>
</p>

CalendarTodo 是一款基于 SwiftUI 与 AppKit 构建的纯原生 macOS 菜单栏应用，零第三方依赖、纯本地运行。鼠标轻触屏幕右边缘即可滑出毛玻璃侧边栏，一站式查看系统日历、双向同步 Apple 提醒事项，并支持中文语音快速录入待办。

## 核心特性

- **屏幕边缘自动滑出 & 多显示器适配**：鼠标移至当前屏幕右侧 16pt 边缘自动滑出侧边栏，离开后自动收起；也可通过菜单栏图标左键切换、右键打开菜单。
- **系统日历与提醒事项深度同步（EventKit）**：
  - 自动读取今日（含已结束与跨天日程）及未来 30 天系统日历日程。
  - 与 Apple 提醒事项双向同步，新建、编辑、勾选完成、删除即时回写，并具备本地 `UserDefaults` 持久化兜底。
- **三视图高效切换**：
  - **今天**：今日完成进度环、下一个焦点日程/待办、逾期提醒、今日日程与待办一览。
  - **接下来**：按自然日合并展示未来 7 天的系统日程与未完成待办。
  - **待办**：支持 `全部 / 待完成 / 已完成 / 逾期` 筛选、关键词搜索、统计概览、双击编辑与悬停快捷操作。
  - 支持点击、拖拽手势及触控板横向双指滚动快速切换 Tab。
- **语音快速添待办**：内置 `SFSpeechRecognizer`（中文）+ `AVAudioEngine` 实时语音转文字，也支持直接键入后一键加入今日待办。
- **深浅色外观切换**：顶栏一键切换浅色 / 深色毛玻璃视觉风格。

## 系统要求

- macOS 14.0 (Sonoma) 及以上
- 首次启动按需授予以下系统权限：
  - **日历**：读取系统日程
  - **提醒事项**：双向同步待办事项
  - **麦克风 & 语音识别**：使用语音快速添加待办（可选）

## 安装与构建

### 方式一：下载预编译版本

前往 [GitHub Releases](https://github.com/wangLinWuYing/CalendarTodo/releases) 下载 `.dmg` 或 `.zip`，将 `CalendarTodo.app` 拖入 `/Applications`。

> 若首次打开提示来自未识别开发者，可在“系统设置 → 隐私与安全性”中允许打开，或执行 `xattr -dr com.apple.quarantine /Applications/CalendarTodo.app`。

### 方式二：从源码构建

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
│   ├── CalendarTodoApp.swift      # App 入口
│   ├── AppDelegate.swift          # 菜单栏图标与生命周期
│   ├── EdgePanelController.swift  # 右侧悬浮滑出面板与多屏边缘监听
│   ├── ContentView.swift          # 主面板框架、顶栏与 Tab 导航
│   ├── Models/
│   │   └── TodoItem.swift         # Priority / TodoItem / CalendarEvent
│   ├── ViewModels/
│   │   └── AppViewModel.swift     # EventKit 同步、待办 CRUD 与本地持久化
│   └── Views/
│       ├── TodayTabView.swift     # 今日概览页
│       ├── UpcomingTabView.swift  # 未来 7 天合并日程与待办页
│       ├── TodosTabView.swift     # 待办筛选与搜索页
│       ├── SharedComponents.swift # 通用行组件与空状态
│       ├── AddTodoView.swift      # 新建 / 编辑待办弹窗
│       └── VoiceView.swift        # 语音识别与快速添加浮层
├── CalendarTodoTests/
│   └── CalendarTodoTests.swift    # 单元测试
└── .github/workflows/
    ├── ci.yml                     # macOS 自动测试与 Release 构建校验
    └── release.yml                # Tag 触发自动打包 ZIP / DMG 并发布 Release
```

## License

[MIT](LICENSE)
