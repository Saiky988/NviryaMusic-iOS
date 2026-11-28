import SwiftUI

struct LiveEqualizerView: View {
    let isPlaying: Bool
    var color: Color = .white
    var barWidth: CGFloat = 3
    var maxHeight: CGFloat = 15

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let phases: [Double] = [0.0, 1.35, 2.7, 0.75]
    private let speeds: [Double] = [5.2, 6.4, 4.7, 5.9]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying || reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2.5) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(color)
                        .frame(width: barWidth, height: barHeight(for: index, at: t))
                }
            }
            .frame(height: maxHeight, alignment: .bottom)
            .animation(.easeOut(duration: 0.25), value: isPlaying)
        }
    }

    private func barHeight(for index: Int, at time: TimeInterval) -> CGFloat {
        guard isPlaying else { return max(3, maxHeight * 0.22) }
        if reduceMotion {
            let staticRatios: [CGFloat] = [0.55, 0.9, 0.7, 0.45]
            return maxHeight * staticRatios[index]
        }
        let primary = sin(time * speeds[index] + phases[index])
        let secondary = cos(time * (speeds[index] * 0.55) + phases[index] * 1.4)
        let normalized = (primary * 0.65 + secondary * 0.35 + 1.0) / 2.0
        return max(3.5, maxHeight * (0.25 + 0.75 * CGFloat(normalized)))
    }
}
