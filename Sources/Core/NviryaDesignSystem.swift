import SwiftUI

/// Unified Nvirya Obsidian Studio visual language (Mochy-inspired dark studio chrome + Nvirya #1D4ED8 Cobalt).
enum NviryaPalette {
    static let canvas = Color(red: 0.04, green: 0.045, blue: 0.065)
    static let surface = Color(red: 0.082, green: 0.090, blue: 0.122)
    static let surfaceElevated = Color(red: 0.118, green: 0.130, blue: 0.175)
    static let stroke = Color.white.opacity(0.085)
    static let strokeStrong = Color.white.opacity(0.16)
    static let inkPrimary = Color.white
    static let inkSecondary = Color.white.opacity(0.62)
    static let inkMuted = Color.white.opacity(0.38)
}

struct NviryaStudioCardModifier: ViewModifier {
    var radius: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(NviryaPalette.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func nviryaCard(radius: CGFloat = 20) -> some View {
        modifier(NviryaStudioCardModifier(radius: radius))
    }
}
