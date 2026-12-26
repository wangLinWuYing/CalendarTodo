import AppKit
import SwiftUI

struct SectionLabel: View {
    let text: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundColor(color)
            Text(text).font(.system(size: 13, weight: .semibold)).foregroundColor(.secondary)
        }.padding(.top, 4)
    }
}

struct TipStrip: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.accentColor)
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct EventRow: View {
    let event: CalendarEvent
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @State private var isExpanded = false
    @State private var showEditEvent = false
    @State private var createdFollowUp = false

    private var meetingLink: MeetingLink? {
        MeetingLinkExtractor.extract(from: event, customDomains: settings.parsedCustomMeetingDomains)
    }

    private var timeText: String {
        if event.isAllDay { return "全天" }
        return "\(CachedFormatters.hhmm(event.startDate)) - \(CachedFormatters.hhmm(event.endDate))"
    }

    private var compactTimeText: String {
        if event.isAllDay { return "全天" }
        return CachedFormatters.hhmm(event.startDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(event.color.map { Color($0) } ?? Color.accentColor)
                    .frame(width: 4, height: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(isExpanded ? 3 : 1)
                    HStack(spacing: 4) {
                        Text(isExpanded ? timeText : compactTimeText)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        if !event.calendar.isEmpty {
                            Text("·").foregroundColor(.secondary.opacity(0.5))
                            Text(event.calendar)
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 4)

                if let meetingLink {
                    Button(action: { NSWorkspace.shared.open(meetingLink.url) }) {
                        Label("入会", systemImage: "video.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.blue, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("打开 \(meetingLink.provider)")
                }
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    if !event.location.isEmpty {
                        Label(event.location, systemImage: "mappin.and.ellipse")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    if !event.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(event.notes.trimmingCharacters(in: .whitespacesAndNewlines))
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineLimit(4)
                    }
                    HStack(spacing: 6) {
                        Button(action: {
                            vm.addTodo(
                                title: "跟进：\(event.title)",
                                notes: event.location.isEmpty ? "" : "地点：\(event.location)",
                                date: event.endDate
                            )
                            createdFollowUp = true
                        }) {
                            Label(createdFollowUp ? "已加入待办" : "转待办", systemImage: createdFollowUp ? "checkmark" : "plus.circle")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(createdFollowUp ? .green : .accentColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background((createdFollowUp ? Color.green : Color.accentColor).opacity(0.1), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(createdFollowUp)

                        Button(action: { showEditEvent = true }) {
                            Label("编辑", systemImage: "pencil")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button(action: { withAnimation { _ = vm.deleteCalendarEvent(id: event.id) } }) {
                            Label("删除", systemImage: "trash")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.red)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.red.opacity(0.1), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Color.primary.opacity(isExpanded ? 0.055 : 0.035), in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.18)) {
                isExpanded.toggle()
            }
        }
        .sheet(isPresented: $showEditEvent) {
            AddEventView(isPresented: $showEditEvent, event: event).environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showEditEvent = false
        }
    }
}

struct TodoDetailRow: View {
    let item: TodoItem
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var focusTimer: FocusTimerManager
    @State private var isHovered = false
    @State private var showEdit = false
    @State private var showTimeBlock = false
    @State private var timeBlockDuration = 30
    @State private var timeBlockScheduled = false
    @State private var asyncChapterWords: Int?

    private var isOverdue: Bool {
        !item.isCompleted && item.date < Date() && !Calendar.current.isDateInToday(item.date)
    }

    private var dateTimeLabel: String {
        let cal = Calendar.current
        let time = CachedFormatters.hhmm(item.date)
        if cal.isDateInToday(item.date) { return "今天 \(time)" }
        if cal.isDateInTomorrow(item.date) { return "明天 \(time)" }
        return "\(CachedFormatters.monthDay(item.date)) \(time)"
    }

    private var displayTitle: String {
        let trimmed = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名待办" : trimmed
    }

    private var checklistEntries: [ChecklistEntry] {
        NoteChecklistParser.parse(item.notes)
    }

    private var chapterBindingMeta: MarkWriteChapterBinding? {
        MarkWriteChapterParser.parse(from: item.notes, countWords: false)
    }

    private var chapterBinding: MarkWriteChapterBinding? {
        guard let meta = chapterBindingMeta else { return nil }
        return MarkWriteChapterBinding(fileURL: meta.fileURL, targetWords: meta.targetWords, currentWords: asyncChapterWords)
    }

    private var notePreview: String {
        let stripped = MarkWriteChapterParser.strippingBindingLines(from: item.notes)
        return NoteChecklistParser.plainNotes(excludingChecklistFrom: stripped)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button(action: { withAnimation(.spring(response: 0.3)) { vm.toggleComplete(item) } }) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundColor(item.isCompleted ? .accentColor : .secondary.opacity(0.4))
                    .frame(width: 32, height: 32)
            }.buttonStyle(.plain).contentShape(Circle()).padding(.top, -3)

            VStack(alignment: .leading, spacing: 4) {
                Text(displayTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(item.isCompleted ? .secondary : .primary)
                    .strikethrough(item.isCompleted, color: .secondary)
                    .lineLimit(3)
                if !notePreview.isEmpty {
                    Text(notePreview).font(.system(size: 13)).foregroundColor(.secondary).lineLimit(3)
                }
                if let chapter = chapterBinding {
                    Button(action: { SuiteBridge.openInMarkWrite(chapter.fileURL) }) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.text.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.teal)
                                Text(chapter.fileName)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                if let current = chapter.currentWords {
                                    if let goal = chapter.targetWords {
                                        Text("\(current) / \(goal) 字")
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .foregroundColor(current >= goal ? .green : .teal)
                                    } else {
                                        Text("\(current) 字")
                                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                                            .foregroundColor(.teal)
                                    }
                                }
                            }
                            if let progress = chapter.progress {
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.teal.opacity(0.16))
                                        Capsule()
                                            .fill(progress >= 1.0 ? Color.green : Color.teal)
                                            .frame(width: max(4, geo.size.width * progress))
                                    }
                                }
                                .frame(height: 4)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Color.teal.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                    .help("在 MarkWrite 中打开 \(chapter.fileName)")
                }
                if !checklistEntries.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(checklistEntries.prefix(4)) { entry in
                            Button(action: {
                                let updated = NoteChecklistParser.toggling(lineIndex: entry.lineIndex, in: item.notes)
                                vm.updateTodo(
                                    item,
                                    title: item.title,
                                    notes: updated,
                                    date: item.date,
                                    priority: item.priority,
                                    listIdentifier: item.listIdentifier,
                                    recurrence: item.recurrence
                                )
                            }) {
                                HStack(spacing: 5) {
                                    Image(systemName: entry.isChecked ? "checkmark.square.fill" : "square")
                                        .font(.system(size: 11))
                                        .foregroundColor(entry.isChecked ? .accentColor : .secondary.opacity(0.6))
                                    Text(entry.text)
                                        .font(.system(size: 11))
                                        .foregroundColor(entry.isChecked ? .secondary : .primary)
                                        .strikethrough(entry.isChecked, color: .secondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 2)
                }
                HStack(spacing: 6) {
                    HStack(spacing: 3) {
                        if isOverdue {
                            Circle().fill(Color.red).frame(width: 4, height: 4)
                        }
                        Text(dateTimeLabel)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(isOverdue ? .red : .secondary)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background((isOverdue ? Color.red : Color.primary).opacity(0.07), in: Capsule())

                    if item.priority != .none {
                        HStack(spacing: 2) {
                            Image(systemName: item.priority.icon).font(.system(size: 9))
                            Text(item.priority.label).font(.system(size: 11, weight: .medium))
                        }
                        .foregroundColor(item.priority.color)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(item.priority.color.opacity(0.1), in: Capsule())
                    }

                    if item.recurrence != .none {
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.2.squarepath").font(.system(size: 9))
                            Text(item.recurrence.label(language: settings.language)).font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(.teal)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Color.teal.opacity(0.1), in: Capsule())
                    }

                    if let listTitle = item.listTitle, !listTitle.isEmpty {
                        Text(listTitle)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.primary.opacity(0.05), in: Capsule())
                    }
                }
            }
            Spacer()
            if isHovered || showTimeBlock {
                HStack(spacing: 4) {
                    if !item.isCompleted {
                        Button(action: {
                            withAnimation(.spring(response: 0.28)) {
                                focusTimer.start(todo: item, durationMinutes: settings.defaultFocusMinutes)
                            }
                        }) {
                            Image(systemName: "timer").font(.system(size: 10))
                                .foregroundColor(.orange)
                                .frame(width: 28, height: 28)
                                .background(Color.orange.opacity(0.12), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .contentShape(Circle())
                        .help("开始 \(settings.defaultFocusMinutes) 分钟专注")

                        Button(action: {
                            timeBlockScheduled = false
                            showTimeBlock = true
                        }) {
                            Image(systemName: "calendar.badge.plus").font(.system(size: 10))
                                .foregroundColor(.blue)
                                .frame(width: 28, height: 28)
                                .background(Color.blue.opacity(0.12), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .contentShape(Circle())
                        .help("安排到系统日历时间块")
                        .popover(isPresented: $showTimeBlock, arrowEdge: .trailing) {
                            timeBlockPopover
                        }
                    }

                    Button(action: { showEdit = true }) {
                        Image(systemName: "pencil").font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.75))
                            .frame(width: 28, height: 28)
                            .background(Color.primary.opacity(0.07), in: Circle())
                    }.buttonStyle(.plain).contentShape(Circle())

                    Button(action: { withAnimation { vm.delete(item) } }) {
                        Image(systemName: "xmark").font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.6))
                            .frame(width: 28, height: 28)
                            .background(Color.primary.opacity(0.07), in: Circle())
                    }.buttonStyle(.plain).contentShape(Circle())
                }
                .transition(.opacity.combined(with: .scale))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 12)
        .background(isHovered ? Color.primary.opacity(0.05) : Color.primary.opacity(0.03),
                    in: RoundedRectangle(cornerRadius: 16))
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { showEdit = true }
        .animation(.easeInOut(duration: 0.15), value: isHovered)
        .sheet(isPresented: $showEdit) {
            AddTodoView(isPresented: $showEdit, item: item).environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showEdit = false
            showTimeBlock = false
        }
        .task(id: chapterBindingMeta?.fileURL) {
            guard let url = chapterBindingMeta?.fileURL else {
                asyncChapterWords = nil
                return
            }
            asyncChapterWords = await Task.detached(priority: .utility) {
                MarkWriteChapterParser.wordCount(at: url)
            }.value
        }
    }

    private var timeBlockPopover: some View {
        let slot = TimeBlockPlanner.nextAvailableSlot(
            durationMinutes: timeBlockDuration,
            busyEvents: vm.visibleCalendarEvents
        )

        return VStack(alignment: .leading, spacing: 10) {
            Text("安排到日历时间块")
                .font(.system(size: 13, weight: .semibold))
            Text("推荐空闲时段：\(CachedFormatters.monthDayTime(slot.start)) - \(CachedFormatters.hhmm(slot.end))")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            Picker("时长", selection: $timeBlockDuration) {
                Text("30 分钟").tag(30)
                Text("60 分钟").tag(60)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Button(action: {
                if vm.scheduleTimeBlock(for: item, start: slot.start, durationMinutes: timeBlockDuration) {
                    timeBlockScheduled = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        showTimeBlock = false
                    }
                }
            }) {
                Text(timeBlockScheduled ? "已写入系统日历" : "写入日历")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(timeBlockScheduled ? Color.green : Color.blue, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(timeBlockScheduled)
        }
        .padding(14)
        .frame(width: 236)
    }
}

struct EmptyState: View {
    let icon: String
    let text: String
    var detail: String = ""

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 26)).foregroundColor(.secondary.opacity(0.3))
            Text(text).font(.system(size: 12)).foregroundColor(.secondary.opacity(0.6))
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity).padding(.top, 36)
    }
}
