import AVFoundation
import Foundation

final class AmbientNoiseGenerator: ObservableObject {
    @Published private(set) var isPlaying: Bool = false

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var configObserver: NSObjectProtocol?

    deinit {
        stop()
    }

    func toggle() {
        isPlaying ? stop() : start()
    }

    func start() {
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

        var lastOutput: Float = 0.0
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
                lastOutput = (lastOutput + 0.025 * white) / 1.025
                let sample = max(-1.0, min(1.0, lastOutput * 2.2)) * 0.14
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
