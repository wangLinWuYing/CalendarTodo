# Changelog · CalendarTodo（边缘日历与专注）

All notable changes to CalendarTodo are documented in this file.

## [3.5.1] - 2027-01-01
### Added
- **Project-Aware Quick Focus Strip (`15 / 25 / 45 分`)**: Start a Pomodoro right from the Today tab without creating a todo first, automatically tagged with your active Personal Workbench project.
- **Workbench Project Context Sync (`project.activated` + `suworkbench://`)**: Cold-start hydration from Workbench's snapshot, clickable active-project chip jumping back to Personal Workbench, and 1-click `+ 待办` prefill.
- **6-Second Batch Undo Toast (`TodoBatchUndoSnapshot`)**: Safely undo evening bulk postponing or overdue rescheduling with a single click.
- **Command Palette (`⌘K`) Expansion**: Added `Esc` dismiss, free-slot copy actions, plain-chat daily report, and clipboard checklist import directly from `⌘K`.

### Fixed
- **UTC Timezone Safety in `FreeSlotFormatter`**: Format slot boundaries strictly in the target calendar's timezone so availability output is consistent across CI and traveling timezones.
- **POSIX Snapshot Hardening**: Enforced `0o700` directory and `0o600` file permissions on `widget-snapshot.json`.
- **Workbench Detection**: `refreshResolvedSuiteApps()` now recognizes `suworkbench://` and `/Applications/Personal Workbench.app`.

## [3.5.0] - 2026-12-31
### Added
- **1-Click Free Slots Copy（「复制近期空闲时段」）**: Scans next 3 workdays (09:30–18:30), automatically skips 2025–2027 China statutory holidays and honors adjusted workdays, with Polite & Concise Chinese copy tones.
- **Plain-Chat Daily Report（「复制群聊纯文本」）**: Zero-Markdown daily summary ready for WeChat, WeCom, Feishu, and DingTalk, integrating ActivityLogger & MarkWrite snapshots.
- **Meeting Shield（「护盾入会」）**: Simultaneously mutes ClipStack and suppresses edge hover pop-out during screen sharing.
- **Evening Batch Postpone & Meeting-Notes Checklist Import**: Move remaining todos to tomorrow 09:00 or paste multi-line action items straight into `- [ ]` checklists.

## [3.4.0] - 2026-12-30
### Added
- **SuSuite (`1 + 4`) Local Protocol**: Focus start/end broadcasts, meeting-starting shield broadcasts, scene presets, and cross-app theme sync.
- **Lunar Calendar, Holidays & Countdown Banner**: Built-in Chinese lunar dates, solar terms, and custom countdown chips.
