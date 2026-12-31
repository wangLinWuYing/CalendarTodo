import SwiftUI

struct TodosTab: View {
    @EnvironmentObject var vm: AppViewModel
    @State private var filter = 0
    @State private var selectedListID: String?
    @State private var showAdd = false
    @State private var query = ""
    @State private var importFeedback: String? = nil
    @FocusState private var searchFocused: Bool

    private var items: [TodoItem] {
        var filtered: [TodoItem]
        switch filter {
        case 1: filtered = vm.todosPending()
        case 2: filtered = vm.todosCompleted()
        case 3: filtered = vm.todosOverdue()
        default: filtered = vm.todos.sorted { $0.date < $1.date }
        }
        if let selectedListID {
            filtered = filtered.filter { $0.listIdentifier == selectedListID }
        }
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return filtered
        }
        let text = query.lowercased()
        return filtered.filter {
            $0.title.lowercased().contains(text)
            || $0.notes.lowercased().contains(text)
            || ($0.listTitle?.lowercased().contains(text) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 5) {
                    ForEach(["全部", "待完成", "已完成", "逾期"].indices, id: \.self) { i in
                        Button(action: { withAnimation { filter = i } }) {
                            Text(["全部", "待完成", "已完成", "逾期"][i])
                                .font(.system(size: 12, weight: filter == i ? .semibold : .regular))
                                .foregroundColor(filter == i ? .accentColor : .secondary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.vertical, 6).padding(.horizontal, 8)
                                .background(filter == i ? Color.accentColor.opacity(0.12) : Color.clear,
                                            in: Capsule())
                        }.buttonStyle(.plain)
                    }
                    Spacer(minLength: 4)
                    Button(action: importFromClipboard) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 30, height: 30)
                            .background(Color.primary.opacity(0.07), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .contentShape(Circle())
                    .accessibilityLabel("从剪贴板导入待办")
                    .help("从剪贴板 / ClipStack 一键转为待办（多行自动拆子清单）")

                    Button(action: { showAdd = true }) {
                        Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.accentColor)
                            .frame(width: 30, height: 30)
                            .background(Color.accentColor.opacity(0.1), in: Circle())
                    }.buttonStyle(.plain).contentShape(Circle())
                        .accessibilityLabel("新建待办")
                        .help("新建待办（⌘N）")
                }

                if vm.availableReminderLists.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            listChip(title: "全部列表", id: nil)
                            ForEach(vm.availableReminderLists) { list in
                                listChip(title: list.title, id: list.id)
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    TextField("搜索待办", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($searchFocused)
                    if !query.isEmpty {
                        Button(action: { query = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary.opacity(0.65))
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal, 18).padding(.vertical, 12)

            Divider().opacity(0.12)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    if let feedback = importFeedback {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundColor(.accentColor)
                            Text(feedback)
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    TodoStatsStrip()
                    TipStrip(icon: "hand.tap", text: "双击待办可编辑，悬停可快速完成、修改或删除")
                    if items.isEmpty {
                        EmptyState(icon: "tray", text: "没有事项", detail: emptyDetail)
                        if vm.todos.isEmpty && query.isEmpty {
                            Button {
                                seedStarterTodos()
                            } label: {
                                Label("导入 3 条示例待办（快速体验）", systemImage: "sparkles")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                                    .foregroundColor(.accentColor)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        ForEach(items) { TodoDetailRow(item: $0) }
                    }
                    Spacer(minLength: 56)
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
            }
        }
        .sheet(isPresented: $showAdd) {
            AddTodoView(isPresented: $showAdd, initialListID: selectedListID).environmentObject(vm)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showAdd = false
            searchFocused = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoOpenNewTodo)) { _ in
            showAdd = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoFocusSearch)) { _ in
            searchFocused = true
        }
    }

    private func importFromClipboard() {
        guard let raw = SuiteBridge.loadLatestClipText(),
              let structured = MeetingNotesChecklistImporter.parse(raw) else {
            showImportFeedback("剪贴板暂无可用文字")
            return
        }
        let parsed = NaturalLanguageTodoParser.parse(structured.title)
        withAnimation {
            vm.addTodo(
                title: parsed.title,
                notes: structured.notes,
                date: parsed.date ?? Date(),
                priority: parsed.priority ?? .none,
                listIdentifier: selectedListID,
                recurrence: parsed.recurrence ?? .none
            )
        }
        let suffix = structured.notes.isEmpty ? "" : "（已附子清单）"
        showImportFeedback("已从剪贴板导入「\(parsed.title)」\(suffix)")
    }

    private func showImportFeedback(_ message: String) {
        withAnimation { importFeedback = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            if importFeedback == message {
                withAnimation { importFeedback = nil }
            }
        }
    }

    private func seedStarterTodos() {
        let now = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        withAnimation {
            vm.addTodo(title: "整理今日最重要的 3 件事", date: now, priority: .high, listIdentifier: selectedListID)
            vm.addTodo(title: "开启 25 分钟细雨专注番茄钟", date: now, priority: .medium, listIdentifier: selectedListID)
            vm.addTodo(title: "明天上午核对本周日程安排", date: tomorrow, priority: .low, listIdentifier: selectedListID)
        }
    }

    private func listChip(title: String, id: String?) -> some View {
        let active = selectedListID == id
        return Button(action: { withAnimation { selectedListID = id } }) {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .regular))
                .foregroundColor(active ? .accentColor : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(active ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.05), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var emptyDetail: String {
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "换个关键词试试看"
        }
        switch filter {
        case 1: return "暂时没有待完成事项"
        case 2: return "完成事项会出现在这里"
        case 3: return "很好，没有逾期待办"
        default: return "点击右上角加号新建一条"
        }
    }
}

struct TodoStatsStrip: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        let counts = vm.todoCounts
        HStack(spacing: 6) {
            StatPill(title: "待完成", value: counts.pending, color: .blue)
            StatPill(title: "已完成", value: counts.completed, color: .green)
            StatPill(title: "逾期", value: counts.overdue, color: .red)
        }
    }
}

struct StatPill: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 1) {
            Text("\(value)")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(value == 0 ? .secondary : color)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }
}
