# CalendarTodo

<p>
  <strong>A lightweight, native macOS 14+ screen-edge calendar &amp; todo sidebar</strong><br />
  <a href="README.md">简体中文</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">Releases</a>
</p>

CalendarTodo is a native macOS menu-bar app built with SwiftUI and AppKit — zero third-party dependencies, 100% local. Reveal the floating translucent sidebar from the screen edge or a global shortcut to check Apple Calendar, sync Apple Reminders, capture todos via natural language or voice, join meetings in one click, run Pomodoro focus sessions, and view desktop widgets.

## Features

- **Screen-Edge Sidebar & Multi-Monitor**: Left or right screen edge docking, configurable hover delay, automatic pause in fullscreen apps, and global hotkey (`⌥ Space` / `⌘⇧C` / `⌥C`).
- **Live EventKit Sync**: Real-time `EKEventStoreChanged`, wake, and midnight refresh; per-calendar visibility toggles and multi-list Reminders filtering.
- **Menu Bar Live Summary**: Show icon only, next event countdown, remaining today todos, or live focus timer countdown.
- **Local Natural Language Parser**: Parse Chinese dates, times, and priorities directly in voice or quick-add input (e.g. `明天下午3点半 发周报 !高`).
- **One-Click Meeting Join**: Detects Tencent Meeting, Feishu/Lark, Zoom, Google Meet, Microsoft Teams, DingTalk, and Webex links directly on event cards.
- **Collapsible Mini-Calendar**: Browse any date in the Upcoming tab and create date-specific todos.
- **Pomodoro Focus Timer & Time Blocking**: Launch 25-minute focus sessions from any todo or schedule it into the next conflict-free Apple Calendar slot (30 / 60 min).
- **WidgetKit & AppIntents**: Native macOS desktop widgets (`systemSmall` / `systemMedium`) and Shortcuts / Spotlight intents.

## Install & Build

```bash
# Homebrew Cask
brew tap wangLinWuYing/tap
brew install --cask calendartodo

# Or build & test from source
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo
xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## License

[MIT](LICENSE)
