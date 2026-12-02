import AVFoundation
import Foundation

// MARK: - Presets & Enums

enum EQPreset: String, CaseIterable, Identifiable, Codable {
    case flat
    case bassBoost
    case electronic
    case vocalBoost
    case pop
    case lateNight
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flat: return "Flat"
        case .bassBoost: return "Bass Boost / Vinahouse"
        case .electronic: return "Electronic"
        case .vocalBoost: return "Vocal Boost"
        case .pop: return "Pop"
        case .lateNight: return "Late Night"
        case .custom: return "Custom"
        }
    }

    var shortTitle: String {
        switch self {
        case .flat: return "Flat"
        case .bassBoost: return "Bass Boost"
        case .electronic: return "Electronic"
        case .vocalBoost: return "Vocal"
        case .pop: return "Pop"
        case .lateNight: return "Late Night"
        case .custom: return "Custom"
        }
    }

    /// 10-band gains (dB) for [32, 64, 125, 250, 500, 1k, 2k, 4k, 8k, 16k] Hz
    var gains: [Float] {
        switch self {
        case .flat:       return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        case .bassBoost:  return [8.5, 7.5, 5.0, 2.0, 0.0, -0.5, 0.5, 2.0, 3.0, 2.5]
        case .electronic: return [5.5, 4.5, 2.0, 0.0, -1.5, 1.0, 2.0, 3.5, 4.5, 5.0]
        case .vocalBoost: return [-2.0, -1.5, -0.5, 1.5, 3.5, 4.5, 4.0, 2.5, 1.0, 0.0]
        case .pop:        return [-1.0, 1.5, 3.0, 3.5, 1.5, 0.0, -1.0, 1.0, 2.5, 3.0]
        case .lateNight:  return [3.0, 2.5, 1.0, 0.5, 0.0, 0.0, -1.5, -2.5, -3.5, -4.0]
        case .custom:     return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        }
    }
}

enum ReverbRoomPreset: String, CaseIterable, Identifiable, Codable {
    case smallRoom
    case mediumHall
    case largeHall
    case cathedral
    case plate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .smallRoom: return "Small Room"
        case .mediumHall: return "Medium Hall"
        case .largeHall: return "Large Hall"
        case .cathedral: return "Cathedral"
        case .plate: return "Plate"
        }
    }

    var decaySeconds: Double {
        switch self {
        case .smallRoom: return 0.6
        case .mediumHall: return 1.4
        case .largeHall: return 2.4
        case .cathedral: return 3.8
        case .plate: return 1.8
        }
    }

    var avPreset: AVAudioUnitReverbPreset {
        switch self {
        case .smallRoom: return .smallRoom
        case .mediumHall: return .mediumHall
        case .largeHall: return .largeHall
        case .cathedral: return .cathedral
        case .plate: return .plate
        }
    }
}

enum AudioVibeMode: String, CaseIterable, Identifiable, Codable {
    case normal
    case slowedReverb
    case nightcore

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "Normal"
        case .slowedReverb: return "Slowed + Reverb"
        case .nightcore: return "Nightcore"
        }
    }

    var rate: Float {
        switch self {
        case .normal: return 1.0
        case .slowedReverb: return 0.85
        case .nightcore: return 1.20
        }
    }

    var pitchCents: Float {
        switch self {
        case .normal: return 0
        case .slowedReverb: return -180
        case .nightcore: return 220
        }
    }
}

// MARK: - AudioFXManager

@MainActor
final class AudioFXManager: ObservableObject {
    static let bandFrequencies: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let bandLabels: [String] = ["32", "64", "125", "250", "500", "1K", "2K", "4K", "8K", "16K"]

    // 10-Band EQ
    @Published var eqEnabled: Bool = false { didSet { persistAndNotify() } }
    @Published var eqPreset: EQPreset = .flat { didSet { persistAndNotify() } }
    @Published var eqBands: [Float] = Array(repeating: 0, count: 10) { didSet { persistAndNotify() } }

    // Loudness, Bass Enhancer & Stereo Balance
    @Published var loudnessEnabled: Bool = false { didSet { persistAndNotify() } }
    @Published var loudnessAmount: Float = 40 { didSet { persistAndNotify() } } // 0...100%
    @Published var stereoBalance: Float = 0 { didSet { persistAndNotify() } }  // -1.0 (L) ... +1.0 (R)

    // Reverb
    @Published var reverbEnabled: Bool = false { didSet { persistAndNotify() } }
    @Published var reverbPreset: ReverbRoomPreset = .mediumHall { didSet { persistAndNotify() } }
    @Published var reverbMix: Float = 22 { didSet { persistAndNotify() } } // 0...65%

    // 8D Spatial Audio
    @Published var spatial8DEnabled: Bool = false { didSet { persistAndNotify() } }
    @Published var spatial8DSpeed: Double = 8.0 { didSet { persistAndNotify() } } // 4...16s per cycle
    @Published var liveSpatialPan: Double = 0 // -1...1 for live 8D radar preview

    // Vibe Mode
    @Published var vibeMode: AudioVibeMode = .normal { didSet { persistAndNotify() } }

    // Instant A/B Bypass ("Hold to Compare Original")
    @Published var isTemporarilyBypassed: Bool = false { didSet { onFXChanged?() } }

    // Hardware Output Route
    @Published private(set) var outputRouteName: String = "iPhone Speaker"
    @Published private(set) var outputRouteIcon: String = "speaker.wave.2.fill"

    var onFXChanged: (() -> Void)?

    var hasActiveEffects: Bool {
        let eqActive = eqEnabled && eqBands.contains(where: { abs($0) > 0.1 })
        let loudActive = loudnessEnabled && loudnessAmount > 1
        let balActive = abs(stereoBalance) > 0.02
        return eqActive || loudActive || balActive || (reverbEnabled && reverbMix > 0.5) || spatial8DEnabled || vibeMode != .normal
    }

    private var isRestoring = false
    nonisolated(unsafe) private var routeObserver: NSObjectProtocol?

    private enum Keys {
        static let eqEnabled = "nvirya_fx_eq_enabled"
        static let eqPreset = "nvirya_fx_eq_preset"
        static let eqBands = "nvirya_fx_eq_bands"
        static let loudnessEnabled = "nvirya_fx_loudness_enabled"
        static let loudnessAmount = "nvirya_fx_loudness_amount"
        static let stereoBalance = "nvirya_fx_stereo_balance"
        static let reverbEnabled = "nvirya_fx_reverb_enabled"
        static let reverbPreset = "nvirya_fx_reverb_preset"
        static let reverbMix = "nvirya_fx_reverb_mix"
        static let spatial8DEnabled = "nvirya_fx_8d_enabled"
        static let spatial8DSpeed = "nvirya_fx_8d_speed"
        static let vibeMode = "nvirya_fx_vibe_mode"
    }

    init() {
        restore()
        refreshOutputRoute()
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshOutputRoute()
            }
        }
    }

    deinit {
        if let obs = routeObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    // MARK: - Actions

    func selectEQPreset(_ preset: EQPreset) {
        Haptics.selection()
        isRestoring = true
        eqPreset = preset
        if preset != .custom {
            eqBands = preset.gains
            eqEnabled = (preset != .flat)
        }
        isRestoring = false
        persistAndNotify()
    }

    func setBand(_ index: Int, gain: Float) {
        guard eqBands.indices.contains(index) else { return }
        let clamped = min(max(gain, -12), 12)
        isRestoring = true
        eqBands[index] = clamped
        eqEnabled = true
        eqPreset = .custom
        isRestoring = false
        persistAndNotify()
    }

    func applyVibeMode(_ mode: AudioVibeMode) {
        Haptics.selection()
        isRestoring = true
        vibeMode = mode
        switch mode {
        case .normal:
            if reverbPreset == .largeHall && abs(reverbMix - 25) < 1 {
                reverbEnabled = false
            }
        case .slowedReverb:
            reverbEnabled = true
            reverbPreset = .largeHall
            reverbMix = 25
        case .nightcore:
            break
        }
        isRestoring = false
        persistAndNotify()
    }

    func resetAll() {
        Haptics.light()
        isRestoring = true
        eqEnabled = false
        eqPreset = .flat
        eqBands = EQPreset.flat.gains
        loudnessEnabled = false
        loudnessAmount = 40
        stereoBalance = 0
        reverbEnabled = false
        reverbPreset = .mediumHall
        reverbMix = 22
        spatial8DEnabled = false
        spatial8DSpeed = 8.0
        liveSpatialPan = 0
        vibeMode = .normal
        isTemporarilyBypassed = false
        isRestoring = false
        persistAndNotify()
    }

    func refreshOutputRoute() {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        guard let port = outputs.first else {
            outputRouteName = "iPhone Speaker"
            outputRouteIcon = "speaker.wave.2.fill"
            return
        }
        switch port.portType {
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
            outputRouteName = port.portName
            outputRouteIcon = port.portName.lowercased().contains("airpods") ? "airpodspro" : "headphones"
        case .headphones, .headsetMic, .usbAudio:
            outputRouteName = port.portName
            outputRouteIcon = "headphones"
        case .airPlay:
            outputRouteName = port.portName
            outputRouteIcon = "airplayaudio"
        case .carAudio:
            outputRouteName = port.portName
            outputRouteIcon = "car.fill"
        default:
            outputRouteName = "iPhone Speaker"
            outputRouteIcon = "speaker.wave.2.fill"
        }
    }

    // MARK: - Persistence

    private func restore() {
        isRestoring = true
        let d = UserDefaults.standard
        eqEnabled = d.bool(forKey: Keys.eqEnabled)
        if let raw = d.string(forKey: Keys.eqPreset), let p = EQPreset(rawValue: raw) {
            eqPreset = p
        }
        if let savedBands = d.array(forKey: Keys.eqBands) as? [Double], savedBands.count == 10 {
            eqBands = savedBands.map { Float(min(max($0, -12), 12)) }
        }
        loudnessEnabled = d.bool(forKey: Keys.loudnessEnabled)
        if d.object(forKey: Keys.loudnessAmount) != nil {
            loudnessAmount = min(max(d.float(forKey: Keys.loudnessAmount), 0), 100)
        }
        if d.object(forKey: Keys.stereoBalance) != nil {
            stereoBalance = min(max(d.float(forKey: Keys.stereoBalance), -1), 1)
        }
        reverbEnabled = d.bool(forKey: Keys.reverbEnabled)
        if let raw = d.string(forKey: Keys.reverbPreset), let r = ReverbRoomPreset(rawValue: raw) {
            reverbPreset = r
        }
        if d.object(forKey: Keys.reverbMix) != nil {
            reverbMix = min(max(d.float(forKey: Keys.reverbMix), 0), 65)
        }
        spatial8DEnabled = d.bool(forKey: Keys.spatial8DEnabled)
        if d.object(forKey: Keys.spatial8DSpeed) != nil {
            spatial8DSpeed = min(max(d.double(forKey: Keys.spatial8DSpeed), 4), 16)
        }
        if let raw = d.string(forKey: Keys.vibeMode), let v = AudioVibeMode(rawValue: raw) {
            vibeMode = v
        }
        isRestoring = false
    }

    private func persistAndNotify() {
        guard !isRestoring else { return }
        let d = UserDefaults.standard
        d.set(eqEnabled, forKey: Keys.eqEnabled)
        d.set(eqPreset.rawValue, forKey: Keys.eqPreset)
        d.set(eqBands.map(Double.init), forKey: Keys.eqBands)
        d.set(loudnessEnabled, forKey: Keys.loudnessEnabled)
        d.set(loudnessAmount, forKey: Keys.loudnessAmount)
        d.set(stereoBalance, forKey: Keys.stereoBalance)
        d.set(reverbEnabled, forKey: Keys.reverbEnabled)
        d.set(reverbPreset.rawValue, forKey: Keys.reverbPreset)
        d.set(reverbMix, forKey: Keys.reverbMix)
        d.set(spatial8DEnabled, forKey: Keys.spatial8DEnabled)
        d.set(spatial8DSpeed, forKey: Keys.spatial8DSpeed)
        d.set(vibeMode.rawValue, forKey: Keys.vibeMode)
        onFXChanged?()
    }
}
