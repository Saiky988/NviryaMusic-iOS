import Accelerate
import AVFoundation
import Foundation

/// Native real-time DSP audio playback engine built on AVAudioEngine:
/// AVAudioPlayerNode -> AVAudioUnitEQ (10-band) -> AVAudioUnitReverb -> AVAudioUnitTimePitch -> mainMixerNode
@MainActor
final class DSPAudioEngine {
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 10)
    private let reverbNode = AVAudioUnitReverb()
    private let timePitchNode = AVAudioUnitTimePitch()

    private var audioFile: AVAudioFile?
    private var sampleRate: Double = 44100
    private var totalFrames: AVAudioFramePosition = 0
    private var startFrameOffset: AVAudioFramePosition = 0
    private var scheduleGeneration: Int = 0
    private var isEngineConfigured: Bool = false
    private var isTapInstalled: Bool = false
    private var spatialTimer: Timer?
    private var spatialPhase: Double = 0

    private(set) var isLoaded: Bool = false
    private(set) var isPlaying: Bool = false
    private(set) var duration: TimeInterval = 0

    var onTrackFinished: (() -> Void)?
    var onBeatLevel: ((Double) -> Void)?

    init() {
        configureGraph()
    }

    deinit {
        spatialTimer?.invalidate()
        engine.stop()
    }

    private func configureGraph() {
        guard !isEngineConfigured else { return }
        isEngineConfigured = true

        // Configure 10 parametric EQ bands
        for i in 0..<10 {
            let band = eqNode.bands[i]
            band.filterType = (i == 0) ? .lowShelf : (i == 9 ? .highShelf : .parametric)
            band.frequency = AudioFXManager.bandFrequencies[i]
            band.bandwidth = 1.0
            band.gain = 0
            band.bypass = false
        }

        reverbNode.loadFactoryPreset(.mediumHall)
        reverbNode.wetDryMix = 0

        timePitchNode.rate = 1.0
        timePitchNode.pitch = 0

        engine.attach(playerNode)
        engine.attach(eqNode)
        engine.attach(reverbNode)
        engine.attach(timePitchNode)

        engine.connect(playerNode, to: eqNode, format: nil)
        engine.connect(eqNode, to: reverbNode, format: nil)
        engine.connect(reverbNode, to: timePitchNode, format: nil)
        engine.connect(timePitchNode, to: engine.mainMixerNode, format: nil)
    }

    private func installBeatTapIfNeeded() {
        guard !isTapInstalled else { return }
        let mixer = engine.mainMixerNode
        let format = mixer.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return }
        isTapInstalled = true

        mixer.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let channelData = buffer.floatChannelData?[0] else { return }
            let frameCount = Int(buffer.frameLength)
            guard frameCount > 0 else { return }
            var rms: Float = 0
            vDSP_rmsqv(channelData, 1, &rms, vDSP_Length(frameCount))
            let normalized = min(max(Double(rms) * 3.4, 0.0), 1.0)
            Task { @MainActor [weak self] in
                guard let self, self.isPlaying else { return }
                self.onBeatLevel?(normalized)
            }
        }
    }

    // MARK: - Load & Playback

    func load(fileURL: URL, startAt: TimeInterval, autoPlay: Bool, fx: AudioFXManager, baseRate: Float) throws {
        stop()
        let file = try AVAudioFile(forReading: fileURL)
        self.audioFile = file
        self.sampleRate = max(file.processingFormat.sampleRate, 8000)
        self.totalFrames = file.length
        self.duration = Double(file.length) / self.sampleRate
        self.isLoaded = true

        // Reconnect playerNode -> eqNode with the file's exact processing format
        engine.disconnectNodeOutput(playerNode)
        engine.connect(playerNode, to: eqNode, format: file.processingFormat)

        apply(fx: fx, baseRate: baseRate)
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
        installBeatTapIfNeeded()

        schedule(from: startAt, autoPlay: autoPlay)
    }

    func play() {
        guard isLoaded else { return }
        if !engine.isRunning {
            try? engine.start()
        }
        if !playerNode.isPlaying {
            playerNode.play()
        }
        isPlaying = true
    }

    func pause() {
        guard isLoaded else { return }
        playerNode.pause()
        isPlaying = false
    }

    func stop() {
        scheduleGeneration &+= 1
        playerNode.stop()
        audioFile = nil
        isLoaded = false
        isPlaying = false
        duration = 0
        startFrameOffset = 0
        totalFrames = 0
        spatialTimer?.invalidate()
        spatialTimer = nil
    }

    func setVolume(_ volume: Float) {
        engine.mainMixerNode.outputVolume = min(max(volume, 0), 1)
    }

    func seek(to time: TimeInterval) {
        guard isLoaded else { return }
        let wasPlaying = isPlaying
        schedule(from: time, autoPlay: wasPlaying)
    }

    var currentTime: TimeInterval {
        guard isLoaded, sampleRate > 0 else { return 0 }
        guard let nodeTime = playerNode.lastRenderTime,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else {
            return min(Double(startFrameOffset) / sampleRate, duration)
        }
        let playedFrames = max(0, playerTime.sampleTime)
        let absoluteFrame = startFrameOffset + playedFrames
        return min(max(Double(absoluteFrame) / sampleRate, 0), duration)
    }

    private func schedule(from time: TimeInterval, autoPlay: Bool) {
        guard let file = audioFile, totalFrames > 0 else { return }
        scheduleGeneration &+= 1
        let gen = scheduleGeneration
        playerNode.stop()

        let clampedTime = min(max(time, 0), max(0, duration - 0.05))
        let startFrame = AVAudioFramePosition(clampedTime * sampleRate)
        let remaining = totalFrames - startFrame
        guard remaining > 128 else {
            isPlaying = false
            onTrackFinished?()
            return
        }

        startFrameOffset = startFrame
        playerNode.scheduleSegment(
            file,
            startingFrame: startFrame,
            frameCount: AVAudioFrameCount(remaining),
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.scheduleGeneration == gen, self.isPlaying else { return }
                self.isPlaying = false
                self.onTrackFinished?()
            }
        }

        if autoPlay {
            if !engine.isRunning {
                try? engine.start()
            }
            playerNode.play()
            isPlaying = true
        } else {
            isPlaying = false
        }
    }

    // MARK: - Live DSP Parameter Updates

    func apply(fx: AudioFXManager, baseRate: Float) {
        if fx.isTemporarilyBypassed {
            eqNode.bypass = true
            eqNode.globalGain = 0
            reverbNode.wetDryMix = 0
            timePitchNode.rate = min(max(baseRate, 0.5), 2.0)
            timePitchNode.pitch = 0
            updateSpatialOscillator(enabled: false, cycleSeconds: fx.spatial8DSpeed, balance: 0, fx: fx)
            return
        }

        // 1. 10-Band Graphic EQ + Loudness Contour & Global Gain
        let loudnessScale = fx.loudnessEnabled ? (fx.loudnessAmount / 100.0) : 0
        let loudnessContour: [Float] = [3.6, 3.0, 1.8, 0.4, 0.0, 0.0, 0.6, 1.4, 2.2, 2.6]
        let anyEQ = fx.eqEnabled || fx.loudnessEnabled
        eqNode.bypass = !anyEQ
        eqNode.globalGain = fx.loudnessEnabled ? (loudnessScale * 4.5) : 0

        for i in 0..<min(10, fx.eqBands.count) {
            let userGain = fx.eqEnabled ? fx.eqBands[i] : 0
            let loudBoost = loudnessContour[i] * loudnessScale
            eqNode.bands[i].gain = min(max(userGain + loudBoost, -12), 14)
        }

        // 2. Reverb (or subtle spatial room when 8D is active)
        reverbNode.loadFactoryPreset(fx.reverbPreset.avPreset)
        if fx.reverbEnabled {
            reverbNode.wetDryMix = fx.reverbMix
        } else if fx.spatial8DEnabled {
            reverbNode.loadFactoryPreset(.mediumHall)
            reverbNode.wetDryMix = 16
        } else {
            reverbNode.wetDryMix = 0
        }

        // 3. TimePitch (Vibe Mode + Playback Speed)
        let effectiveRate = (fx.vibeMode == .normal) ? baseRate : fx.vibeMode.rate
        timePitchNode.rate = min(max(effectiveRate, 0.5), 2.0)
        timePitchNode.pitch = fx.vibeMode.pitchCents

        // 4. 8D Spatial Pan Oscillator or Stereo Balance
        updateSpatialOscillator(
            enabled: fx.spatial8DEnabled,
            cycleSeconds: fx.spatial8DSpeed,
            balance: fx.stereoBalance,
            fx: fx
        )
    }

    private func updateSpatialOscillator(enabled: Bool, cycleSeconds: Double, balance: Float, fx: AudioFXManager) {
        spatialTimer?.invalidate()
        spatialTimer = nil

        guard enabled else {
            playerNode.pan = min(max(balance, -1), 1)
            fx.liveSpatialPan = Double(playerNode.pan)
            return
        }

        let period = max(4.0, min(cycleSeconds, 16.0))
        let tickInterval = 1.0 / 30.0
        spatialTimer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { [weak self, weak fx] _ in
            Task { @MainActor [weak self, weak fx] in
                guard let self, self.isPlaying else { return }
                self.spatialPhase += (2.0 * Double.pi * tickInterval) / period
                if self.spatialPhase > 2.0 * Double.pi {
                    self.spatialPhase -= 2.0 * Double.pi
                }
                let panVal = sin(self.spatialPhase) * 0.88
                self.playerNode.pan = Float(panVal)
                fx?.liveSpatialPan = panVal
            }
        }
    }
}
