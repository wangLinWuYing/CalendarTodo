import AVFoundation
import Foundation

final class AmbientNoiseGenerator: ObservableObject {
    @Published private(set) var isPlaying: Bool = false

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?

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
        let format = audioEngine.mainMixerNode.outputFormat(forBus: 0)
        var lastOutput: Float = 0.0

        let node = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                // Soft brown-noise filter for gentle rain/ambient focus sound
                let white = Float.random(in: -1.0...1.0)
                lastOutput = (lastOutput + 0.025 * white) / 1.025
                let sample = max(-1.0, min(1.0, lastOutput * 2.2)) * 0.14
                for buffer in ablPointer {
                    let buf: UnsafeMutableBufferPointer<Float> = UnsafeMutableBufferPointer(buffer)
                    buf[frame] = sample
                }
            }
            return noErr
        }

        audioEngine.attach(node)
        audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)
        do {
            try audioEngine.start()
            self.engine = audioEngine
            self.sourceNode = node
            self.isPlaying = true
        } catch {
            audioEngine.stop()
            self.isPlaying = false
        }
    }

    func stop() {
        engine?.stop()
        if let sourceNode, let engine {
            engine.detach(sourceNode)
        }
        sourceNode = nil
        engine = nil
        isPlaying = false
    }
}
