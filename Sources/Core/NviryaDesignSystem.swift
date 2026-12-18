import SwiftUI

/// Pure Mochy-aligned monochrome dark palette (zero AI-slop gradients or neon borders).
enum NviryaPalette {
    static let canvas = Color.black
    static let surface = Color(red: 0.11, green: 0.11, blue: 0.118)          // #1C1C1E (Mochy BubbleColor)
    static let surfaceElevated = Color(red: 0.16, green: 0.16, blue: 0.175) // #29292D
    static let iconCircle = Color(red: 0.20, green: 0.20, blue: 0.22)       // #333338 (Mochy IconBgColor)
    static let stroke = Color.white.opacity(0.08)
    static let strokeStrong = Color.white.opacity(0.16)
    static let inkPrimary = Color.white
    static let inkSecondary = Color.white.opacity(0.66)
    static let inkMuted = Color.white.opacity(0.46)
}

/// Renders the user's real Nvirya Play mark from Assets.xcassets (zero generic SF symbols).
struct NviryaMarkView: View {
    let size: CGFloat

    var body: some View {
        Image("NviryaMark")
            .resizable()
            .renderingMode(.original)
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

struct NviryaBubbleModifier: ViewModifier {
    var radius: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(NviryaPalette.surface)
            )
    }
}

extension View {
    func nviryaCard(radius: CGFloat = 20) -> some View {
        modifier(NviryaBubbleModifier(radius: radius))
    }
}
