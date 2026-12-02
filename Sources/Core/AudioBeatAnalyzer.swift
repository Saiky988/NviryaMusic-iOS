import AVFoundation
import Foundation
import MediaToolbox

@MainActor
final class BeatPulseStore: ObservableObject {
    @Published var beatIntensity: Double = 0
}

private final class AudioTapContext {
    let onBeat: (Double) -> Void
    var lowPassState: Float = 0
    var smoothedLevel: Float = 0
    var lastDispatchTime: CFTimeInterval = 0

    init(onBeat: @escaping (Double) -> Void) {
        self.onBeat = onBeat
    }
}

enum AudioBeatAnalyzer {
    /// Attaches a lightweight MTAudioProcessingTap to an AVPlayerItem's first audio track
    /// to extract real-time low-frequency bass/beat energy (0.0...1.0) without re-routing audio.
    static func attachTap(
        to item: AVPlayerItem,
        onBeat: @escaping @Sendable (Double) -> Void
    ) {
        Task {
            guard let audioTracks = try? await item.asset.loadTracks(withMediaType: .audio),
                  let track = audioTracks.first else {
                return
            }

            let context = AudioTapContext(onBeat: onBeat)
            let opaqueContext = Unmanaged.passRetained(context).toOpaque()

            var callbacks = MTAudioProcessingTapCallbacks(
                version: kMTAudioProcessingTapCallbacksVersion_0,
                clientInfo: opaqueContext,
                init: { _, clientInfo, tapStorageOut in
                    tapStorageOut.pointee = clientInfo
                },
                finalize: { tap in
                    let storage = MTAudioProcessingTapGetStorage(tap)
                    Unmanaged<AudioTapContext>.fromOpaque(storage).release()
                },
                prepare: { _, _, _ in },
                unprepare: { _ in },
                process: { tap, numberFrames, _, bufferListInOut, numberFramesOut, flagsOut in
                    var flags = MTAudioProcessingTapFlags()
                    let status = MTAudioProcessingTapGetSourceAudio(
                        tap,
                        numberFrames,
                        bufferListInOut,
                        &flags,
                        nil,
                        numberFramesOut
                    )
                    flagsOut.pointee = flags
                    guard status == noErr, numberFramesOut.pointee > 0 else { return }

                    let storage = MTAudioProcessingTapGetStorage(tap)
                    let ctx = Unmanaged<AudioTapContext>.fromOpaque(storage).takeUnretainedValue()

                    let bufferList = UnsafeMutableAudioBufferListPointer(bufferListInOut)
                    guard let firstBuf = bufferList.first,
                          let dataPtr = firstBuf.mData else { return }

                    let sampleCount = min(Int(numberFramesOut.pointee), Int(firstBuf.mDataByteSize) / MemoryLayout<Float>.size)
                    guard sampleCount > 0 else { return }

                    let samples = dataPtr.bindMemory(to: Float.self, capacity: sampleCount)
                    var bassSumSq: Float = 0
                    let step = max(1, sampleCount / 256)
                    var lp = ctx.lowPassState
                    let alpha: Float = 0.08 // Simple 1-pole low-pass emphasizing bass/kick band

                    var count = 0
                    var i = 0
                    while i < sampleCount {
                        let s = samples[i]
                        lp += alpha * (s - lp)
                        bassSumSq += lp * lp
                        count += 1
                        i += step
                    }
                    ctx.lowPassState = lp

                    guard count > 0 else { return }
                    let rms = sqrt(bassSumSq / Float(count))
                    // Normalize punchy bass transients into 0.0...1.0
                    let normalized = min(1.0, max(0.0, (rms - 0.03) * 4.5))
                    let attack: Float = normalized > ctx.smoothedLevel ? 0.45 : 0.14
                    ctx.smoothedLevel += attack * (normalized - ctx.smoothedLevel)

                    let now = CFAbsoluteTimeGetCurrent()
                    if now - ctx.lastDispatchTime >= 0.05 { // Cap UI dispatch to ~20Hz
                        ctx.lastDispatchTime = now
                        let value = Double(ctx.smoothedLevel)
                        ctx.onBeat(value)
                    }
                }
            )

            #if compiler(>=6.2)
            var tapRef: MTAudioProcessingTap?
            let createStatus = MTAudioProcessingTapCreate(
                kCFAllocatorDefault,
                &callbacks,
                kMTAudioProcessingTapCreationFlag_PostEffects,
                &tapRef
            )
            guard createStatus == noErr, let tap = tapRef else {
                Unmanaged<AudioTapContext>.fromOpaque(opaqueContext).release()
                return
            }
            #else
            var tapRef: Unmanaged<MTAudioProcessingTap>?
            let createStatus = MTAudioProcessingTapCreate(
                kCFAllocatorDefault,
                &callbacks,
                kMTAudioProcessingTapCreationFlag_PostEffects,
                &tapRef
            )
            guard createStatus == noErr, let tap = tapRef?.takeRetainedValue() else {
                Unmanaged<AudioTapContext>.fromOpaque(opaqueContext).release()
                return
            }
            #endif

            let params = AVMutableAudioMixInputParameters(track: track)
            params.audioTapProcessor = tap

            let mix = AVMutableAudioMix()
            mix.inputParameters = [params]

            await MainActor.run {
                item.audioMix = mix
            }
        }
    }
}
