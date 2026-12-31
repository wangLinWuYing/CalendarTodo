import AVFoundation
import Foundation

enum AmbientSoundProfile: String, CaseIterable, Identifiable {
    case rain
    case forest
    case fireplace
    case study

    var id: String { rawValue }

    var label: String {
        switch self {
        case .rain: return "细雨"
        case .forest: return "林风"
        case .fireplace: return "炉火"
        case .study: return "书房"
        }
    }

    var englishLabel: String {
        switch self {
        case .rain: return "Rain"
        case .forest: return "Forest"
        case .fireplace: return "Hearth"
        case .study: return "Study"
        }
    }
}

final class AmbientNoiseGenerator: ObservableObject {
    @Published private(set) var isPlaying: Bool = false
    @Published var profile: AmbientSoundProfile = .rain

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var configObserver: NSObjectProtocol?

    deinit {
        stop()
    }

    func toggle(profile: AmbientSoundProfile? = nil) {
        if let profile { self.profile = profile }
        isPlaying ? stop() : start(profile: self.profile)
    }

    func setProfile(_ newProfile: AmbientSoundProfile) {
        guard profile != newProfile else { return }
        profile = newProfile
        if isPlaying {
            stop()
            start(profile: newProfile)
        }
    }

    func start(profile: AmbientSoundProfile? = nil) {
        if let profile { self.profile = profile }
        guard !isPlaying else { return }
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            isPlaying = true
            return
        }

        let audioEngine = AVAudioEngine()
        let outputFormat = audioEngine.mainMixerNode.outputFormat(forBus: 0)
        guard outputFormat.sampleRate > 0, outputFormat.channelCount > 0,
              let renderFormat = AVAudioFormat(
                standardFormatWithSampleRate: outputFormat.sampleRate,
                channels: outputFormat.channelCount
              ) else {
            isPlaying = false
            return
        }

        let activeProfile = self.profile
        let sampleRate = Float(outputFormat.sampleRate)
        var lastOutput: Float = 0.0
        var lowOutput: Float = 0.0
        var phase: Float = 0.0
        var crackleDecay: Float = 0.0
        // Lock-free xorshift32 PRNG safe for real-time audio render thread (avoids syscalls/locks).
        var rngState: UInt32 = 0x9E37_79B9

        let node = AVAudioSourceNode(format: renderFormat) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            for frame in 0..<frames {
                rngState ^= rngState << 13
                rngState ^= rngState >> 17
                rngState ^= rngState << 5
                let white = (Float(rngState) / Float(UInt32.max)) * 2.0 - 1.0

                let sample: Float
                switch activeProfile {
                case .rain:
                    lastOutput = (lastOutput + 0.025 * white) / 1.025
                    sample = max(-1.0, min(1.0, lastOutput * 2.2)) * 0.14
                case .forest:
                    phase += 0.18 / sampleRate
                    if phase > 1.0 { phase -= 1.0 }
                    let swell = 0.65 + 0.35 * sinf(phase * 2.0 * .pi)
                    lastOutput = (lastOutput + 0.018 * white) / 1.018
                    lowOutput = (lowOutput + 0.005 * lastOutput) / 1.005
                    sample = max(-1.0, min(1.0, (lastOutput * 0.6 + lowOutput * 1.8) * swell)) * 0.15
                case .fireplace:
                    lastOutput = (lastOutput + 0.012 * white) / 1.012
                    if (rngState & 0x3FFF) == 0 {
                        crackleDecay = 0.35
                    }
                    let crackle = crackleDecay * white
                    crackleDecay *= 0.992
                    sample = max(-1.0, min(1.0, lastOutput * 2.6 + crackle)) * 0.15
                case .study:
                    lastOutput = (lastOutput + 0.05 * white) / 1.05
                    lowOutput = (lowOutput + 0.009 * lastOutput) / 1.009
                    sample = max(-1.0, min(1.0, (lastOutput * 0.45 + lowOutput * 1.25))) * 0.10
                }

                for buffer in ablPointer {
                    let buf: UnsafeMutableBufferPointer<Float> = UnsafeMutableBufferPointer(buffer)
                    if frame < buf.count {
                        buf[frame] = sample
                    }
                }
            }
            return noErr
        }

        audioEngine.attach(node)
        audioEngine.connect(node, to: audioEngine.mainMixerNode, format: renderFormat)
        do {
            try audioEngine.start()
            self.engine = audioEngine
            self.sourceNode = node
            self.isPlaying = true
            self.configObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: audioEngine,
                queue: .main
            ) { [weak self] _ in
                self?.stop()
            }
        } catch {
            audioEngine.stop()
            audioEngine.detach(node)
            self.isPlaying = false
        }
    }

    func stop() {
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
            self.configObserver = nil
        }
        engine?.stop()
        if let sourceNode, let engine {
            engine.detach(sourceNode)
        }
        sourceNode = nil
        engine = nil
        isPlaying = false
    }
}
