# CalendarTodo

<p>
  <strong>轻量、原生的 macOS 14+ 屏幕边缘日程与待办驾驶舱</strong><br />
  <a href="README_EN.md">English</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">下载 Release</a>
</p>

<p>
  <img src="https://img.shields.io/badge/macOS-14.0+-000000?logo=apple&logoColor=white" alt="macOS 14.0+" />
  <img src="https://img.shields.io/badge/Dependencies-0-2ea44f" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT License" />
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases/latest">
    <img src="https://img.shields.io/github/v/release/wangLinWuYing/CalendarTodo?label=Release" alt="Latest Release" />
  </a>
</p>

CalendarTodo 是一款基于 SwiftUI 与 AppKit 构建的纯原生 macOS 贴边日程与专注应用，属于 [素序 · SuSuite（1 + 4）](https://wanglinwuying.github.io/SuSuite/) 开源免费生态，零第三方依赖、100% 本地运行。支持**边缘侧边栏 / 菜单栏下拉**双形态，集 Apple 日历双向同步、中国农历/24 节气/2025–2027 法定「休/班」、**近 3 工作日一键发约会空档**、**护盾入会防投屏社死**、**群聊直贴纯文本日报**、番茄钟四档本机合成氛围音与「素瓷日签」桌面小组件于一体。

> **Homebrew 一键安装**：`brew install --cask wangLinWuYing/tap/calendartodo` · [隐私与权限说明](PRIVACY.md)

## 界面预览

<table>
  <tr>
    <td align="center" width="34%">
      <img src="docs/screenshots/today-light.png" alt="今日侧边栏（浅色）" /><br />
      <sub>今日概览 · 一键入会 · 备注 Checklist</sub>
    </td>
    <td align="center" width="34%">
      <img src="docs/screenshots/timeline-dark.png" alt="深色时间轴与专注番茄钟" /><br />
      <sub>深色模式 · 番茄钟白噪音 · 拖拽时间轴</sub>
    </td>
    <td align="center" width="32%">
      <img src="docs/screenshots/insights.png" alt="7 天时间洞察与全家桶联动" /><br />
      <sub>7 天洞察 · ActivityLogger 联动 · MarkWrite 导出</sub>
    </td>
  </tr>
</table>

## 核心特性（v3.5.0）

### 职场与日常高光能力（Wave 6–11 新增）
- **中国农历、24 节气、法定「休/班」与自定义倒数日**：内置 2025–2027 法定节假日与调休补班角标，支持添加发薪日/交稿日/生日倒数日，并同步至「素瓷日签」自适应桌面小组件。
- **近 3 个工作日一键发约会空档**：自动扫描未来 3 个工作日（自动跳过法定休假日、兼容调休补班，过滤 <30 分钟碎片），一键复制礼貌/简洁中文约会空档话术。
- **「护盾入会」投屏防社死**：会前悬浮提醒一键开启投屏护盾，同步通知 ClipStack 暂停剪贴板记录并临时屏蔽边缘侧栏滑出。
- **群聊直贴纯文本日报 & 晚间收尾（支持 6 秒撤销）**：今日卡片与 `⌘K` 支持一键复制零 Markdown 符号的微信/飞书群聊日报；点「余项移明早 9:00」一键收工，附 6 秒撤销条不怕误触；复制多行会议纪要一键拆成带 `- [ ]` 子清单的待办。
- **四档本机合成氛围音**：内置细雨、林风、炉火、书房四档纯代码合成白噪音与风铃完成提示音，零音频包体积、不联网。

### 交互与窗口形态
- **双形态窗口（边缘侧边栏 / 菜单栏下拉）**：自由切换左右屏幕边缘悬停滑出或经典菜单栏下拉 Popover；支持多显示器定位、Pin 钉住常驻与全屏应用防误触。
- **`⌘K` 快捷命令面板 & 全局热键**：全局快捷键（默认 `⌥ Space`）随时唤出；面板内 `⌘K` 模糊搜索直达所有高频动作，配合 `⌘1/2/3/4`、`⌘N`、`⌘F`、`⌘R`、`⌘,`、`Esc` 全键盘操作。
- **会前强提醒悬浮条**：会议前 1 / 2 / 5 分钟屏幕顶部弹出毛玻璃提醒，支持**立即入会**、**5 分钟后稍后提醒（Snooze）**、仅限会议日程开关及自定义公司会议域名。
- **菜单栏实时摘要**：可选仅图标、下一个日程倒计时、今日待办数；开启专注计时时自动切换为实时倒计时。
- **双语 & 外观 & 自动更新**：简体中文 / English 切换，跟随系统 / 浅色 / 深色三态，`SMAppService` 开机自启，内置 GitHub Releases 更新检查。

### 日历、提醒事项与规划力
- **EventKit 实时双向同步与完整编辑**：监听 `EKEventStoreChanged`、唤醒与跨零点刷新；支持直接在侧边栏新建、编辑、删除系统日程，以及在时间轴视图**拖拽日程块按 15 分钟步进改期**。
- **会议空档智能建议（纯本地规则引擎）**：自动扫描当日会议之间 `≥ 30 分钟` 空闲时段，结合最高优先级待办一键**排程时间块**或**立即专注**。
- **中英双语自然语言 + 重复语境解析**：支持如 `明天下午3点半 发周报 !高`、`tomorrow 3:30pm Review PR every week !high`、`工作日 9:30 晨会`，自动识别时间、优先级与重复规则（原生同步 `EKRecurrenceRule`）。
- **备注内轻量 Checklist**：自动解析待办备注中的 `- [ ]` / `- [x]` 清单项，卡片内直接勾选并回写 Apple 提醒事项，Mac 与 iPhone 无缝同步。
- **可折叠迷你月历 & 世界时钟条**：按月浏览任意日期并直接新建当日待办；可选在“接下来”顶部显示多时区世界时钟。

### 深度专注与效率全家桶联动
- **多时长番茄钟 + 纯代码合成雨声白噪音**：支持 `15 / 25 / 45 / 60m` 专注与 `5m` 短休循环，通过 `AVAudioEngine` 零素材实时合成舒缓白噪音。
- **7 天时间洞察 × `ActivityLogger`**：纯本地统计会议 vs 深度专注趋势；自动读取本地 [ActivityLogger](https://github.com/wangLinWuYing/ActivityLogger) 只读快照，叠加展示 7 天实际活跃时长、深度专注块与高频分类。
- **一键转待办 × `ClipStack`**：待办页与 `⌘K` 面板支持一键读取剪贴板 / [ClipStack](https://github.com/wangLinWuYing/ClipStack) 最新内容并自动 NLP 解析入库，同时开放 `calendartodo://add?title=...`。
- **周报直出 × `MarkWrite`**：在设置中配置 [MarkWrite](https://github.com/wangLinWuYing/MarkWrite) 本地写作目录后，可在时间洞察页一键导出带日期的 Markdown 周报文件。
- **交互式桌面小组件 & 快捷指令**：`CalendarTodoWidget` 支持桌面直接勾选完成待办，配合 `AppIntents` 接入系统快捷指令与 Spotlight。

## 安装与构建

### 下载预编译版本

前往 [GitHub Releases](https://github.com/wangLinWuYing/CalendarTodo/releases) 下载 `.dmg` 或 `.zip`，拖入 `/Applications`。

> 首次打开若提示未识别开发者，可执行 `xattr -dr com.apple.quarantine /Applications/CalendarTodo.app`。

### 从源码构建与测试

```bash
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo

xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## 素序 · SuSuite 原生效率生态（1 + 4）

CalendarTodo 是开源免费本地效率生态 [素序 · SuSuite（1 + 4）](https://wanglinwuying.github.io/SuSuite/)（[总览仓库](https://github.com/wangLinWuYing/SuSuite)）的规划与专注中枢，五款单品均可独立使用，组合安装可自动激活双向联动与跨应用浅色/深色外观同步：

| 应用 | 定位 | 与 CalendarTodo 的联动 |
| --- | --- | --- |
| [素序工作台](https://github.com/wangLinWuYing/personal-workbench) | 项目总控 · 窗口布局 · 七日作品集 | 工作台「一键 25 分钟专注仪式」与车票待办直通 CalendarTodo |
| --- | --- | --- |
| [ClipStack](https://github.com/wangLinWuYing/ClipStack) | 剪贴板历史 · OCR · 粘贴栈 | `⌘K` 任意历史一键转待办；会前提醒自动触发 ClipStack 隐身防共享屏幕暴露 |
| **CalendarTodo**（当前） | 屏幕边缘日程 · 待办 · 番茄钟 | 广播专注与会前事件，聚合三方数据一键导出周报并拉起 MarkWrite |
| [MarkWrite](https://github.com/wangLinWuYing/MarkWrite) | 中文长篇 Markdown 写作 · EPUB | 番茄钟自动联动专注模式；洞察页叠加今日写作字数，周报直出即开 |
| [ActivityLogger](https://github.com/wangLinWuYing/ActivityLogger) | 加密操作节奏 · 专注块 · 复盘 | 洞察页叠加 7 天实际活跃与专注块；番茄钟结束自动记入加密项目工时 |

## License

[MIT](LICENSE)
