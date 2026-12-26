import SwiftUI
import Speech
import AVFoundation

class VoiceRecognizer: ObservableObject {
    @Published var transcript: String = ""
    @Published var isRecording: Bool = false
    @Published var error: String = ""

    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var engine: AVAudioEngine?
    private var tapInstalled = false
    private var isRequestingAuth = false

    init() {
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    }

    deinit {
        stop()
    }

    func toggle() {
        isRecording ? stop() : start()
    }

    private func start() {
        guard !isRecording, !isRequestingAuth else { return }
        isRequestingAuth = true
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRequestingAuth = false
                guard status == .authorized else {
                    self.error = "需要语音识别权限"
                    return
                }
                self.beginRecording()
            }
        }
    }

    private func beginRecording() {
        guard !isRecording else { return }
        guard let recognizer, recognizer.isAvailable else {
            error = "语音识别当前不可用"
            return
        }
        transcript = ""
        error = ""

        let audioEngine = AVAudioEngine()
        let node = audioEngine.inputNode
        let fmt = node.outputFormat(forBus: 0)
        guard fmt.channelCount > 0, fmt.sampleRate > 0 else {
            error = "未检测到可用麦克风"
            return
        }

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        self.engine = audioEngine
        self.request = req

        task = recognizer.recognitionTask(with: req) { [weak self] result, err in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                }
                if err != nil || result?.isFinal == true {
                    self.stop()
                }
            }
        }
        node.installTap(onBus: 0, bufferSize: 1024, format: fmt) { buf, _ in
            req.append(buf)
        }
        tapInstalled = true

        do {
            try audioEngine.start()
            isRecording = true
        } catch {
            self.error = "麦克风启动失败"
            stop()
        }
    }

    func stop() {
        let teardown = { [weak self] in
            guard let self else { return }
            guard self.isRecording || self.tapInstalled || self.request != nil || self.task != nil || self.engine != nil else {
                return
            }
            if let engine = self.engine {
                if engine.isRunning {
                    engine.stop()
                }
                if self.tapInstalled {
                    engine.inputNode.removeTap(onBus: 0)
                    self.tapInstalled = false
                }
            }
            self.request?.endAudio()
            self.task?.cancel()
            self.request = nil
            self.task = nil
            self.engine = nil
            self.isRecording = false
        }
        if Thread.isMainThread {
            teardown()
        } else {
            DispatchQueue.main.async(execute: teardown)
        }
    }
}

struct VoiceButton: View {
    @EnvironmentObject var vm: AppViewModel
    @StateObject private var voice = VoiceRecognizer()
    @State private var showPanel = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            if showPanel {
                QuickVoiceTodoPanel(voice: voice, showPanel: $showPanel)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Button(action: {
                withAnimation(.spring(response: 0.35)) { showPanel.toggle() }
                if !showPanel { voice.stop() }
            }) {
                ZStack {
                    Circle()
                        .fill(voice.isRecording ? Color.red : Color.accentColor)
                        .frame(width: 52, height: 52)
                        .shadow(color: (voice.isRecording ? Color.red : Color.accentColor).opacity(0.3), radius: 12, y: 6)
                    Image(systemName: voice.isRecording ? "waveform" : "mic.fill")
                        .font(.system(size: 19, weight: .semibold)).foregroundColor(.white)
                }
            }.buttonStyle(.plain).contentShape(Circle())
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoPanelWillHide)) { _ in
            showPanel = false
            voice.stop()
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarTodoParentTapped)) { _ in
            showPanel = false
            voice.stop()
        }
    }
}

struct QuickVoiceTodoPanel: View {
    @EnvironmentObject var vm: AppViewModel
    @ObservedObject var voice: VoiceRecognizer
    @Binding var showPanel: Bool
    @State private var draft = ""
    @FocusState private var draftFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.green)
                Text("快速添加待办")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Button(action: { withAnimation { showPanel = false }; voice.stop() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 32, height: 32)
                }.buttonStyle(.plain).contentShape(Circle())
            }

            Text("支持自然语言时间与优先级，如“明天下午3点 开会 !高”。")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .lineLimit(1)

            transcriptBox

            if parsedDraft.hasMetadata {
                HStack(spacing: 6) {
                    if let d = parsedDraft.date {
                        Label(formatParsedDate(d), systemImage: "clock")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.accentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.1), in: Capsule())
                    }
                    if let p = parsedDraft.priority, p != .none {
                        Label("\(p.label)优先级", systemImage: p.icon)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(p.color)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(p.color.opacity(0.1), in: Capsule())
                    }
                    if let r = parsedDraft.recurrence, r != .none {
                        Label(r.label(), systemImage: "arrow.2.squarepath")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.teal)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.teal.opacity(0.1), in: Capsule())
                    }
                }
            }

            if !voice.error.isEmpty {
                Text(voice.error).font(.system(size: 11)).foregroundColor(.red)
            }

            HStack(spacing: 8) {
                Button(action: { voice.toggle() }) {
                    Label(voice.isRecording ? "停止" : "录音",
                          systemImage: voice.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 11))
                        .foregroundColor(voice.isRecording ? .red : .primary)
                        .frame(minWidth: 112, minHeight: 42)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain).contentShape(RoundedRectangle(cornerRadius: 12))

                Spacer()

                Button(action: { submit() }) {
                    Label("添加", systemImage: "plus")
                        .font(.system(size: 11, weight: .semibold)).foregroundColor(.white)
                        .frame(minWidth: 120, minHeight: 42)
                        .background(trimmedDraft.isEmpty
                            ? Color.accentColor.opacity(0.4) : Color.accentColor,
                            in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 12))
                .disabled(trimmedDraft.isEmpty)
            }
        }
        .onChange(of: voice.transcript) { _, newValue in
            draft = newValue
        }
        .padding(16)
        .frame(width: 312)
        .fixedSize(horizontal: false, vertical: true)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                draftFocused = true
            }
        }
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedDraft: ParsedTodoDraft {
        NaturalLanguageTodoParser.parse(trimmedDraft)
    }

    private func formatParsedDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "M/d HH:mm"
        return f.string(from: date)
    }

    private var transcriptBox: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.primary.opacity(0.06))
            if draft.isEmpty && !voice.isRecording {
                Text("例如：今晚九点整理周计划")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary.opacity(0.5))
                    .padding(12)
            }
            TextEditor(text: $draft)
                .font(.system(size: 14))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color.clear)
                .focused($draftFocused)
        }
        .frame(height: 96)
    }

    private func submit() {
        let raw = trimmedDraft
        guard !raw.isEmpty else { return }
        voice.stop()
        let parsed = NaturalLanguageTodoParser.parse(raw)
        vm.addTodo(
            title: parsed.title,
            date: parsed.date ?? Date(),
            priority: parsed.priority ?? .none,
            recurrence: parsed.recurrence ?? .none
        )
        draft = ""
        voice.transcript = ""
        showPanel = false
    }
}
