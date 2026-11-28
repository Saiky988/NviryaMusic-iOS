import SwiftUI

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var useUltraThin: Bool = false

    func body(content: Content) -> some View {
        content
            .background(
                Group {
                    if useUltraThin {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    } else {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.thinMaterial)
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.primary.opacity(0.18),
                                Color.primary.opacity(0.05),
                                Color.primary.opacity(0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 16, ultraThin: Bool = false) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, useUltraThin: ultraThin))
    }
}

struct FavoriteBurstButton: View {
    let isFavorite: Bool
    let tint: Color
    var inactiveColor: Color = .white.opacity(0.85)
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burstScale: CGFloat = 1.0
    @State private var ringOpacity: Double = 0
    @State private var ringScale: CGFloat = 0.6

    var body: some View {
        Button {
            Haptics.medium()
            let becomingFavorite = !isFavorite
            action()
            if becomingFavorite && !reduceMotion {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) {
                    burstScale = 1.32
                }
                ringScale = 0.6
                ringOpacity = 0.75
                withAnimation(.easeOut(duration: 0.45)) {
                    ringScale = 1.75
                    ringOpacity = 0
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) {
                        burstScale = 1.0
                    }
                }
            }
        } label: {
            ZStack {
                Circle()
                    .stroke(tint, lineWidth: 2)
                    .frame(width: 28, height: 28)
                    .scaleEffect(ringScale)
                    .opacity(ringOpacity)

                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(isFavorite ? tint : inactiveColor)
                    .scaleEffect(burstScale)
            }
            .frame(width: 36, height: 36)
            .background(Color.white.opacity(0.12), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFavorite ? "Remove from Favorites" : "Add to Favorites")
    }
}
