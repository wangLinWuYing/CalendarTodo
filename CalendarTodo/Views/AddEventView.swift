import SwiftUI

struct AddEventView: View {
    @EnvironmentObject var vm: AppViewModel
    @Binding var isPresented: Bool
    private let editingEvent: CalendarEvent?
    @State private var quickInput = ""
    @State private var title = ""
    @State private var location = ""
    @State private var notes = ""
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var isAllDay = false
    @State private var errorText = ""
    @FocusState private var quickFocused: Bool

    init(isPresented: Binding<Bool>, initialDate: Date = Date(), event: CalendarEvent? = nil) {
        _isPresented = isPresented
        self.editingEvent = event
        if let event {
            _title = State(initialValue: event.title)
            _location = State(initialValue: event.location)
            _notes = State(initialValue: event.notes)
            _startDate = State(initialValue: event.startDate)
            _endDate = State(initialValue: event.endDate)
            _isAllDay = State(initialValue: event.isAllDay)
        } else {
            let cal = Calendar.current
            let nextHour = cal.date(byAdding: .hour, value: 1, to: initialDate) ?? initialDate
            let comps = cal.dateComponents([.year, .month, .day, .hour], from: nextHour)
            let start = cal.date(from: comps) ?? nextHour
            _startDate = State(initialValue: start)
            _endDate = State(initialValue: start.addingTimeInterval(3600))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 3) {
                Text(editingEvent == nil ? "新建系统日程" : "编辑系统日程")
                    .font(.system(size: 15, weight: .semibold))
                if editingEvent == nil {
                    Text("支持自然语言快速填充，如“明天 14:00-15:00 评审 @会议室A”")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)

            if editingEvent == nil {
                HStack(spacing: 6) {
                    TextField("输入自然语言后点解析…", text: $quickInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .focused($quickFocused)
                        .onSubmit { applyQuickParse() }
                    Button("解析") { applyQuickParse() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.accentColor)
                        .disabled(quickInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
            }

            TextField("日程标题", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(9)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))

            TextField("地点或会议链接（可选）", text: $location)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .padding(9)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))

            Toggle("全天日程", isOn: $isAllDay)
                .font(.system(size: 12))

            VStack(alignment: .leading, spacing: 6) {
                DatePicker("开始", selection: $startDate, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    .font(.system(size: 12))
                    .onChange(of: startDate) { _, newStart in
                        if endDate <= newStart {
                            endDate = newStart.addingTimeInterval(3600)
                        }
                    }
                if !isAllDay {
                    DatePicker("结束", selection: $endDate, in: startDate..., displayedComponents: [.date, .hourAndMinute])
                        .font(.system(size: 12))
                }
            }

            TextField("备注（可选）", text: $notes)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .padding(9)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))

            if !errorText.isEmpty {
                Text(errorText).font(.system(size: 11)).foregroundColor(.red)
            }

            HStack(spacing: 8) {
                if let editingEvent {
                    Button("删除") {
                        _ = vm.deleteCalendarEvent(id: editingEvent.id)
                        isPresented = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.red)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 9))
                }

                Button("取消") { isPresented = false }
                    .buttonStyle(.plain).font(.system(size: 13)).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))

                Button(editingEvent == nil ? "写入日历" : "保存修改") { submit() }
                    .buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(trimmedTitle.isEmpty ? Color.blue.opacity(0.4) : Color.blue, in: RoundedRectangle(cornerRadius: 9))
                    .disabled(trimmedTitle.isEmpty)
            }
        }
        .padding(18)
        .frame(width: 320)
        .onAppear {
            if editingEvent == nil { quickFocused = true }
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func applyQuickParse() {
        let raw = quickInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let parsed = NaturalLanguageEventParser.parse(raw)
        title = parsed.title
        startDate = parsed.startDate
        endDate = parsed.endDate
        if !parsed.location.isEmpty { location = parsed.location }
        isAllDay = false
    }

    private func submit() {
        let ok: Bool
        if let editingEvent {
            ok = vm.updateCalendarEvent(
                id: editingEvent.id,
                title: trimmedTitle,
                startDate: startDate,
                endDate: isAllDay ? startDate : endDate,
                location: location.trimmingCharacters(in: .whitespacesAndNewlines),
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                isAllDay: isAllDay
            )
        } else {
            ok = vm.addCalendarEvent(
                title: trimmedTitle,
                startDate: startDate,
                endDate: isAllDay ? startDate : endDate,
                location: location.trimmingCharacters(in: .whitespacesAndNewlines),
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                isAllDay: isAllDay
            )
        }
        if ok {
            isPresented = false
        } else {
            errorText = "请先授予系统日历访问权限"
        }
    }
}
