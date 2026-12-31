# CalendarTodo · 边缘日历与专注

> **The screen-edge calendar, todo, and Pomodoro focus drawer of [SuSuite (1 + 4)](https://github.com/wangLinWuYing/SuSuite).**  
> Glide your cursor to the screen edge (or press `⌥ C`) to check today's schedule, copy free meeting slots, start a focus session, and sync natively with Apple Calendar & Reminders — **100% local, MIT open-source, permanently free**.

[中文文档](README.md) · [SuSuite Portal](https://wanglinwuying.github.io/SuSuite/) · [Protocol Spec](https://github.com/wangLinWuYing/SuSuite/blob/main/PROTOCOL.md) · [Privacy](https://github.com/wangLinWuYing/SuSuite/blob/main/PRIVACY.md)

---

## Highlights

- **Zero-Friction Screen-Edge Drawer (`⌥ C`)**: Always 1 glide away, never clutters your Dock or desktop.
- **1-Click Free Slots Copy**: Computes open slots across the next 3 workdays (respecting 2025–2027 China statutory holidays & adjusted workdays) in polite or concise copy.
- **Meeting Shield（「护盾入会」）**: One click joins your meeting, mutes ClipStack into Incognito Mode, and pauses edge pop-outs while sharing your screen.
- **Plain-Chat Daily Report & Evening Wrap-Up**: Copy zero-Markdown daily reports for WeChat / Feishu / Slack, batch-move unfinished todos to tomorrow 09:00 (with 6-second Undo), or import clipboard bullet lists as checklists.
- **Pomodoro Focus & SuSuite Sync**: Completed focus blocks automatically log into ActivityLogger, mute distractions in ClipStack/MarkWrite, and reflect your active Personal Workbench project.

---

## Install (macOS 14+)

```bash
brew tap wangLinWuYing/tap
brew install --cask calendartodo
```

Or download `CalendarTodo-*.dmg` from [GitHub Releases](https://github.com/wangLinWuYing/CalendarTodo/releases).

---

## Build & Test

```bash
TZ=UTC xcodebuild test -project CalendarTodo.xcodeproj -scheme CalendarTodo -configuration Debug -derivedDataPath /tmp/ct-dd CODE_SIGNING_ALLOWED=NO
```

---

## License

MIT © [wangLinWuYing](https://github.com/wangLinWuYing)
