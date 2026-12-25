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

    private var timeText: String {
        if event.isAllDay { return "全天" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: event.startDate)
    }

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(event.color.map { Color($0) } ?? Color.accentColor)
                .frame(width: 4, height: 42)
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                HStack(spacing: 4) {
                    Text(timeText).font(.system(size: 12)).foregroundColor(.secondary)
                    if !event.calendar.isEmpty {
                        Text("·").foregroundColor(.secondary.opacity(0.5))
                        Text(event.calendar).font(.system(size: 12)).foregroundColor(.secondary).lineLimit(1)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct TodoDetailRow: View {
    let item: TodoItem
    @EnvironmentObject var vm: AppViewModel
    @State private var isHovered = false
    @State private var showEdit = false

    private var isOverdue: Bool {
        !item.isCompleted && item.date < Date() && !Calendar.current.isDateInToday(item.date)
    }

    private var dateTimeLabel: String {
        let cal = Calendar.current
        let tf = DateFormatter()
        tf.dateFormat = "HH:mm"
        let time = tf.string(from: item.date)
        if cal.isDateInToday(item.date) { return "今天 \(time)" }
        if cal.isDateInTomorrow(item.date) { return "明天 \(time)" }
        let df = DateFormatter()
        df.dateFormat = "M/d"
        return "\(df.string(from: item.date)) \(time)"
    }

    private var displayTitle: String {
        let trimmed = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名待办" : trimmed
    }

    private var notePreview: String {
        item.notes.trimmingCharacters(in: .whitespacesAndNewlines)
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
                }
            }
            Spacer()
            if isHovered {
                HStack(spacing: 4) {
                    Button(action: { showEdit = true }) {
                        Image(systemName: "pencil").font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.75))
                            .frame(width: 30, height: 30)
                            .background(Color.primary.opacity(0.07), in: Circle())
                    }.buttonStyle(.plain).contentShape(Circle())

                    Button(action: { withAnimation { vm.delete(item) } }) {
                        Image(systemName: "xmark").font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.6))
                            .frame(width: 30, height: 30)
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
        }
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
