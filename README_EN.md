# CalendarTodo

<p>
  <strong>A lightweight, native macOS 14+ screen-edge calendar &amp; todo sidebar</strong><br />
  <a href="README.md">简体中文</a> ·
  <a href="https://github.com/wangLinWuYing/CalendarTodo/releases">Releases</a>
</p>

CalendarTodo is a native macOS menu-bar app built with SwiftUI and AppKit — zero third-party dependencies, fully local. Hover near the right edge of your screen to slide out a translucent sidebar showing Apple Calendar events, two-way synced Apple Reminders, and quick voice-to-todo capture.

## Features

- **Screen-Edge Slide-Out & Multi-Monitor Support**: Move your cursor to the right 16pt edge of the active display to reveal the floating panel; move away to auto-hide, or toggle via the menu bar icon.
- **EventKit Sync (Calendar & Reminders)**:
  - Displays today's events (including earlier and multi-day events) and upcoming events for the next 30 days.
  - Two-way sync with Apple Reminders for creating, editing, completing, and deleting todos, backed by local `UserDefaults` persistence.
- **Three Focused Tabs**:
  - **Today**: Completion progress ring, next focus item, overdue reminders, today's events, and todos.
  - **Upcoming**: Next 7 days combining Calendar events and pending todos by day.
  - **Todos**: Filters (`All`, `Pending`, `Completed`, `Overdue`), live search, summary counters, double-click editing, and hover actions.
  - Switch tabs via click, drag gesture, or horizontal two-finger trackpad scroll.
- **Quick Voice Todo Capture**: Built-in `SFSpeechRecognizer` + `AVAudioEngine` dictation alongside direct keyboard entry.
- **Light & Dark Mode Toggle**: Instant theme switch from the header bar.

## Requirements

- macOS 14.0 (Sonoma) or later
- Permissions requested on demand:
  - **Calendar**: Read system calendar events
  - **Reminders**: Sync todos with Apple Reminders
  - **Microphone & Speech Recognition**: Optional, for voice todo input

## Build & Test

```bash
git clone https://github.com/wangLinWuYing/CalendarTodo.git
cd CalendarTodo

# Run unit tests
xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug CODE_SIGNING_ALLOWED=NO

# Build Release app
xcodebuild build -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Release -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO
```

## License

[MIT](LICENSE)
