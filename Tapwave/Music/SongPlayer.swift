import AVFoundation
import QuartzCore

/// Plays a rendered song and exposes a sample-accurate song clock based on host time.
final class SongPlayer {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var buffer: AVAudioPCMBuffer?

    private var startHostSeconds: Double = 0
    private var pausedAt: Double?
    private var latency: Double = 0

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: SongRenderer.sampleRate, channels: 1)!
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
    }

    func load(samples: [Float]) {
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
        buf.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            if let base = src.baseAddress, let dst = buf.floatChannelData?[0] {
                dst.update(from: base, count: samples.count)
            }
        }
        buffer = buf
    }

    /// Starts playback `leadIn` seconds from now. Song time is negative until then.
    func start(leadIn: Double) {
        guard let buffer else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setPreferredIOBufferDuration(0.005)
        try? session.setActive(true)
        latency = session.outputLatency + session.ioBufferDuration

        node.stop()
        if !engine.isRunning { try? engine.start() }
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)

        let startHost = mach_absolute_time() + AVAudioTime.hostTime(forSeconds: leadIn)
        node.play(at: AVAudioTime(hostTime: startHost))
        startHostSeconds = AVAudioTime.seconds(forHostTime: startHost)
        pausedAt = nil
    }

    /// Current position in the song, in seconds, as heard by the player.
    var time: Double {
        if let pausedAt { return pausedAt }
        return CACurrentMediaTime() - startHostSeconds - latency
    }

    func pause() {
        guard pausedAt == nil else { return }
        pausedAt = time
        node.pause()
    }

    func resume() {
        guard let p = pausedAt else { return }
        if p < 0 {
            start(leadIn: -p)
            return
        }
        node.play()
        startHostSeconds = CACurrentMediaTime() - p - latency
        pausedAt = nil
    }

    func stop() {
        node.stop()
        engine.stop()
    }
}
