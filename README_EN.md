# CalendarTodo

<p>
  <strong>A lightweight, native macOS 14+ screen-edge calendar &amp; todo cockpit</strong><br />
  <a href="README.md">简体中文</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">Releases</a>
</p>

<p>
  <img src="https://img.shields.io/badge/macOS-14.0+-000000?logo=apple&logoColor=white" alt="macOS 14.0+" />
  <img src="https://img.shields.io/badge/Dependencies-0-2ea44f" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT License" />
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases/latest">
    <img src="https://img.shields.io/github/v/release/wangLinWuYing/CalendarTodo?label=Release" alt="Latest Release" />
  </a>
</p>

CalendarTodo is a 100% local, zero-dependency native macOS menu-bar app built with SwiftUI &amp; AppKit. Switch between a screen-edge slide-out sidebar and a classic menu-bar popover, manage Apple Calendar &amp; Reminders in real time, join meetings from pre-meeting floating alerts, reschedule on a draggable Day Timeline, focus with synthesized ambient rain noise, and bridge seamlessly with ActivityLogger, ClipStack, and MarkWrite.

## Screenshots

<table>
  <tr>
    <td align="center" width="34%">
      <img src="docs/screenshots/today-light.png" alt="Today Sidebar Light" /><br />
      <sub>Today · One-Click Join · Note Checklists</sub>
    </td>
    <td align="center" width="34%">
      <img src="docs/screenshots/timeline-dark.png" alt="Dark Timeline and Focus Timer" /><br />
      <sub>Dark Mode · Focus + Noise · Draggable Timeline</sub>
    </td>
    <td align="center" width="32%">
      <img src="docs/screenshots/insights.png" alt="7-Day Time Insights and Suite Bridge" /><br />
      <sub>7-Day Insights · ActivityLogger · MarkWrite Export</sub>
    </td>
  </tr>
</table>

## Highlights

- **Dual Window Style & `⌘K` Command Palette**: Switch between Edge Sidebar (left/right, multi-monitor, fullscreen pause, Pin) and Menu-Bar Popover; jump to any action with `⌘K` or global hotkey (`⌥ Space`).
- **Pre-Meeting Floating Alert**: Pops 1 / 2 / 5 minutes ahead with one-click **Join**, **5m Snooze**, link-only filter, and custom corporate meeting domains.
- **Full Event CRUD & Draggable Timeline**: Create, edit, delete, and drag-to-reschedule Apple Calendar events directly on the hourly Day Timeline; smart free-gap advisor suggests the best todo for open slots.
- **Bilingual NLP, Recurrence & Note Checklists**: Parse Chinese & English dates, times, priorities, and recurrence rules (`EKRecurrenceRule`), plus interactive `- [ ]` checklists synced inside Reminders notes.
- **Focus Timer with Zero-Asset Ambient Noise**: 15/25/45/60m Pomodoro sessions, 5m breaks, menu bar countdown, and real-time `AVAudioEngine` synthesized rain/brown noise.
- **macOS Productivity Suite Bridge**:
  - **× ActivityLogger**: Overlays 7-day active time, focus blocks, and top categories inside Time Insights.
  - **× ClipStack**: One-click clipboard / ClipStack to NLP todo conversion (`calendartodo://add?title=...`).
  - **× MarkWrite**: One-click dated Markdown weekly report export into your MarkWrite folder.
- **Interactive WidgetKit, World Clock & AppIntents**: Check off todos right on desktop widgets, view multi-timezone clocks, and automate via Shortcuts.

## Build & Test

```bash
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo
xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## License

[MIT](LICENSE)
