# CalendarTodo

<p>
  <strong>A lightweight, native macOS 14+ screen-edge calendar &amp; todo cockpit</strong><br />
  <a href="README.md">简体中文</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">Releases</a>
</p>

CalendarTodo is a 100% local, zero-dependency native macOS menu-bar app built with SwiftUI &amp; AppKit. Reveal the translucent sidebar from the screen edge or a global shortcut to manage Apple Calendar, two-way sync Apple Reminders, join meetings from pre-meeting floating alerts, run Pomodoro focus sessions, plan on a Day Timeline, check off todos from interactive desktop widgets, and review 7-day Time Insights.

## Screenshots

<table>
  <tr>
    <td align="center" width="34%">
      <img src="docs/screenshots/today-light.png" alt="Today Sidebar Light" /><br />
      <sub>Today · One-Click Join · Recurring Todos</sub>
    </td>
    <td align="center" width="34%">
      <img src="docs/screenshots/timeline-dark.png" alt="Dark Timeline and Focus Timer" /><br />
      <sub>Dark Mode · Focus Timer · Day Timeline</sub>
    </td>
    <td align="center" width="32%">
      <img src="docs/screenshots/insights.png" alt="7-Day Time Insights" /><br />
      <sub>7-Day Time Insights · Weekly Markdown</sub>
    </td>
  </tr>
</table>

## Highlights

- **Screen-Edge Sidebar & Pin Mode**: Left/right docking, multi-monitor support, configurable hover delay, fullscreen pause, Pin button, and global hotkey (`⌥ Space` / `⌘⇧C` / `⌥C`).
- **Pre-Meeting Floating Alert**: Pops a translucent banner 1 / 2 / 5 minutes before meetings with a one-click **Join** button (Tencent Meeting, Feishu/Lark, Zoom, Google Meet, Teams, DingTalk, Webex).
- **Live EventKit Sync & Recurring Todos**: Real-time `EKEventStoreChanged`, wake, and midnight sync; per-calendar visibility, multi-list filtering, and `EKRecurrenceRule` support.
- **Day Timeline, Mini-Calendar & NL Parsing**: Switch Today between List and hourly Timeline, browse any date in the collapsible mini-calendar, and parse Chinese natural language dates/times/priorities locally.
- **Pomodoro Focus Timer & Time Blocking**: 15/25/45/60m focus sessions with 5m breaks, menu bar countdown, daily focus stats, and conflict-free 30/60m calendar time blocking.
- **7-Day Time Insights & Reports**: Local analytics comparing meeting time vs. deep focus and todo completion, with one-click Markdown daily/weekly report export.
- **Interactive WidgetKit, URL Scheme & AppIntents**: Check off todos right on macOS desktop widgets, automate via `calendartodo://` URLs and Shortcuts, plus built-in GitHub Releases update checking and bilingual UI (ZH / EN).

## Install & Build

```bash
# Homebrew Cask
brew tap wangLinWuYing/tap
brew install --cask calendartodo

# Build & Test from source
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo
xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## License

[MIT](LICENSE)
