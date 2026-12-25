import SwiftUI

struct AddTodoView: View {
    @EnvironmentObject var vm: AppViewModel
    @Binding var isPresented: Bool
    @State private var title = ""
    @State private var notes = ""
    @State private var date = Date()
    @State private var priority: Priority = .none
    @FocusState private var focused: Bool
    private let editingItem: TodoItem?

    init(isPresented: Binding<Bool>, item: TodoItem? = nil) {
        _isPresented = isPresented
        editingItem = item
        _title = State(initialValue: item?.title ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _date = State(initialValue: item?.date ?? Date())
        _priority = State(initialValue: item?.priority ?? .none)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 3) {
                Text(editingItem == nil ? "新建事项" : "编辑事项")
                    .font(.system(size: 15, weight: .semibold))
                Text("给事项一个时间，边栏会自动放进今天或接下来")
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
            .frame(height: 92)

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
            .frame(height: 100)

            DatePicker("日期", selection: $date, displayedComponents: [.date, .hourAndMinute])
                .font(.system(size: 13)).labelsHidden()

            QuickDateRow(date: $date)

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
        .padding(20).frame(width: 300)
        .onAppear { focused = true }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func submit() {
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editingItem {
            vm.updateTodo(editingItem, title: trimmedTitle, notes: cleanNotes, date: date, priority: priority)
        } else {
            vm.addTodo(title: trimmedTitle, notes: cleanNotes, date: date, priority: priority)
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
