import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct AddTodoView: View {
    @EnvironmentObject var vm: AppViewModel
    @Binding var isPresented: Bool
    @State private var title = ""
    @State private var notes = ""
    @State private var date = Date()
    @State private var priority: Priority = .none
    @State private var recurrence: RecurrenceRuleOption = .none
    @State private var selectedListID: String?
    @FocusState private var focused: Bool
    private let editingItem: TodoItem?

    init(isPresented: Binding<Bool>, item: TodoItem? = nil, initialDate: Date = Date(), initialListID: String? = nil) {
        _isPresented = isPresented
        editingItem = item
        _title = State(initialValue: item?.title ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _date = State(initialValue: item?.date ?? initialDate)
        _priority = State(initialValue: item?.priority ?? .none)
        _recurrence = State(initialValue: item?.recurrence ?? .none)
        _selectedListID = State(initialValue: item?.listIdentifier ?? initialListID)
    }

    private var parsedPreview: ParsedTodoDraft {
        NaturalLanguageTodoParser.parse(title)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 3) {
                Text(editingItem == nil ? "新建事项" : "编辑事项")
                    .font(.system(size: 15, weight: .semibold))
                Text("支持输入如“明天下午3点 发周报 !高”自动解析")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.06))
                if title.isEmpty {
                    Text("事项标题")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary.opacity(0.55))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                }
                TextEditor(text: $title)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .padding(5)
                    .focused($focused)
            }
            .frame(height: 82)

            if parsedPreview.hasMetadata {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.accentColor)
                    Text(parsedSummary(parsedPreview))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button("应用") {
                        applyParsed(parsedPreview)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.accentColor)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.06))
                if notes.isEmpty {
                    Text("备注（可选）")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary.opacity(0.55))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                }
                TextEditor(text: $notes)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(5)
            }
            .frame(height: 84)

            HStack(spacing: 6) {
                Button(action: pickMarkWriteDocument) {
                    Label("绑定 MarkWrite 章节…", systemImage: "doc.text.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.teal)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.teal.opacity(0.11), in: Capsule())
                }
                .buttonStyle(.plain)
                .help("选择一个 Markdown 文稿并关联到此待办，卡片将展示字数进度并支持点击直达 MarkWrite")

                if MarkWriteChapterParser.parse(from: notes, countWords: false) != nil {
                    ForEach([1000, 2000, 3000], id: \.self) { goal in
                        Button("\(goal)字") {
                            applyGoalWords(goal)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }
                Spacer(minLength: 0)
            }

            DatePicker("日期", selection: $date, displayedComponents: [.date, .hourAndMinute])
                .font(.system(size: 13)).labelsHidden()

            QuickDateRow(date: $date)

            if vm.availableReminderLists.count > 1 {
                HStack {
                    Text("列表").font(.system(size: 12)).foregroundColor(.secondary)
                    Spacer()
                    Picker("", selection: $selectedListID) {
                        Text("默认列表").tag(String?.none)
                        ForEach(vm.availableReminderLists) { list in
                            Text(list.title).tag(Optional(list.id))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
            }

            HStack {
                Text("重复").font(.system(size: 12)).foregroundColor(.secondary)
                Spacer()
                Picker("", selection: $recurrence) {
                    ForEach(RecurrenceRuleOption.allCases) { opt in
                        Text(opt.label()).tag(opt)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("优先级").font(.system(size: 12)).foregroundColor(.secondary)
                HStack(spacing: 6) {
                    ForEach(Priority.allCases, id: \.self) { p in
                        Button(action: { priority = p }) {
                            HStack(spacing: 4) {
                                if p != .none { Image(systemName: p.icon).font(.system(size: 10)) }
                                Text(p == .none ? "无" : p.label).font(.system(size: 12, weight: priority == p ? .semibold : .regular))
                            }
                            .foregroundColor(priority == p ? (p == .none ? .primary : p.color) : .secondary)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(priority == p
                                ? (p == .none ? Color.primary.opacity(0.1) : p.color.opacity(0.12)) : Color.primary.opacity(0.05),
                                in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 10) {
                Button("取消") { isPresented = false }
                    .buttonStyle(.plain).font(.system(size: 13)).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(Color.primary.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 9))

                Button(editingItem == nil ? "添加" : "保存") { submit() }
                    .buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(trimmedTitle.isEmpty ? Color.accentColor.opacity(0.4) : Color.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 9)).disabled(trimmedTitle.isEmpty)
            }
        }
        .padding(20).frame(width: 312)
        .onAppear { focused = true }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func parsedSummary(_ draft: ParsedTodoDraft) -> String {
        var parts: [String] = []
        if let d = draft.date {
            let f = DateFormatter()
            f.dateFormat = "M/d HH:mm"
            parts.append(f.string(from: d))
        }
        if let p = draft.priority, p != .none {
            parts.append("\(p.label)优")
        }
        if let r = draft.recurrence, r != .none {
            parts.append(r.label())
        }
        return parts.joined(separator: " · ")
    }

    private func applyParsed(_ draft: ParsedTodoDraft) {
        title = draft.title
        if let d = draft.date { date = d }
        if let p = draft.priority { priority = p }
        if let r = draft.recurrence { recurrence = r }
    }

    private func pickMarkWriteDocument() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        panel.message = "选择要关联的 MarkWrite Markdown 章节"
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let stripped = MarkWriteChapterParser.strippingBindingLines(from: notes)
        let existingGoal = MarkWriteChapterParser.parse(from: notes, countWords: false)?.targetWords
        var lines: [String] = []
        if !stripped.isEmpty { lines.append(stripped) }
        lines.append("MarkWrite: \(url.path)")
        if let existingGoal { lines.append("目标: \(existingGoal)") }
        notes = lines.joined(separator: "\n")
        if trimmedTitle.isEmpty {
            title = "写作：\(url.deletingPathExtension().lastPathComponent)"
        }
    }

    private func applyGoalWords(_ goal: Int) {
        let lines = notes
            .components(separatedBy: .newlines)
            .filter { raw in
                let t = raw.trimmingCharacters(in: .whitespaces).lowercased()
                return !t.hasPrefix("goal:") && !raw.trimmingCharacters(in: .whitespaces).hasPrefix("目标:") && !raw.trimmingCharacters(in: .whitespaces).hasPrefix("目标：")
            }
        var updated = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        updated.append("目标: \(goal)")
        notes = updated.joined(separator: "\n")
    }

    private func submit() {
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editingItem {
            vm.updateTodo(editingItem, title: trimmedTitle, notes: cleanNotes, date: date, priority: priority, listIdentifier: selectedListID, recurrence: recurrence)
        } else {
            vm.addTodo(title: trimmedTitle, notes: cleanNotes, date: date, priority: priority, listIdentifier: selectedListID, recurrence: recurrence)
        }
        isPresented = false
    }
}

struct QuickDateRow: View {
    @Binding var date: Date
    @State private var selected: String?
    private let calendar = Calendar.current

    var body: some View {
        HStack(spacing: 6) {
            QuickDateButton(title: "今天", icon: "sun.max", isSelected: selected == "今天") {
                selected = "今天"
                setDate(dayOffset: 0, hour: 18, minute: 0)
            }
            QuickDateButton(title: "明天", icon: "calendar", isSelected: selected == "明天") {
                selected = "明天"
                setDate(dayOffset: 1, hour: 9, minute: 0)
            }
            QuickDateButton(title: "今晚", icon: "moon", isSelected: selected == "今晚") {
                selected = "今晚"
                setDate(dayOffset: 0, hour: 21, minute: 0)
            }
        }
    }

    private func setDate(dayOffset: Int, hour: Int, minute: Int) {
        let base = calendar.date(byAdding: .day, value: dayOffset, to: Date()) ?? Date()
        var comps = calendar.dateComponents([.year, .month, .day], from: base)
        comps.hour = hour
        comps.minute = minute
        date = calendar.date(from: comps) ?? base
    }
}

struct QuickDateButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(isSelected ? .white : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(isSelected ? Color.accentColor : Color.primary.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}
