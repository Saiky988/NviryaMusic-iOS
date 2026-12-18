import SwiftUI

/// Native SwiftUI port of Mochy's LaunchIntro choreography:
/// 1. Pure black canvas holds the user's real NviryaMark in the center with a subtle expanding ripple ring.
/// 2. The mark gently settles, then flies up-left toward Home's brand mark with a brief soft blur while the black veil clears.
struct LaunchIntroOverlay: View {
    let onFinished: () -> Void

    @State private var markScale: CGFloat = 0.84
    @State private var markOpacity: Double = 0.0
    @State private var rippleScale: CGFloat = 0.65
    @State private var rippleOpacity: Double = 0.0
    @State private var flyingToHeader: Bool = false
    @State private var backdropOpacity: Double = 1.0

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let targetX: CGFloat = 34
            let targetY: CGFloat = max(geo.safeAreaInsets.top, 44) + 22

            ZStack {
                Color.black
                    .opacity(backdropOpacity)
                    .ignoresSafeArea()

                // Expanding subtle ripple ring behind the mark
                Circle()
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1.5)
                    .frame(width: 96, height: 96)
                    .scaleEffect(rippleScale)
                    .opacity(rippleOpacity)
                    .position(x: W * 0.5, y: H * 0.5)

                // User's real NviryaMark gliding from center -> Home top-left mark
                NviryaMarkView(size: flyingToHeader ? 28 : 82)
                    .scaleEffect(markScale)
                    .opacity(markOpacity)
                    .blur(radius: flyingToHeader ? 1.5 : 0)
                    .position(
                        x: flyingToHeader ? targetX : W * 0.5,
                        y: flyingToHeader ? targetY : H * 0.5
                    )
            }
            .frame(width: W, height: H)
            .allowsHitTesting(backdropOpacity > 0.05)
            .task {
                // Phase 1: Soft spring entrance + ripple
                withAnimation(.spring(response: 0.42, dampingFraction: 0.74)) {
                    markScale = 1.0
                    markOpacity = 1.0
                }
                withAnimation(.easeOut(duration: 0.62)) {
                    rippleScale = 2.15
                    rippleOpacity = 0.45
                }
                try? await Task.sleep(nanoseconds: 240_000_000)
                withAnimation(.easeOut(duration: 0.36)) {
                    rippleOpacity = 0.0
                }

                // Phase 2: Hold briefly while Home warms up
                try? await Task.sleep(nanoseconds: 280_000_000)

                // Phase 3: Flight to top-left Home mark & reveal UI
                withAnimation(.timingCurve(0.22, 0.85, 0.28, 1.0, duration: 0.56)) {
                    flyingToHeader = true
                    backdropOpacity = 0.0
                }
                try? await Task.sleep(nanoseconds: 420_000_000)
                withAnimation(.easeOut(duration: 0.16)) {
                    markOpacity = 0.0
                }
                try? await Task.sleep(nanoseconds: 180_000_000)
                onFinished()
            }
        }
        .ignoresSafeArea()
    }
}
