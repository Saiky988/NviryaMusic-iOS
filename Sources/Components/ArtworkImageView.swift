import SwiftUI

struct ArtworkImageView: View {
    let candidates: [URL]
    let size: CGFloat?
    var cornerRadius: CGFloat = 8

    @State private var image: UIImage?

    init(url: URL?, size: CGFloat, cornerRadius: CGFloat = 8) {
        self.candidates = url.map { [$0] } ?? []
        self.size = size
        self.cornerRadius = cornerRadius
    }

    init(candidates: [URL], size: CGFloat? = nil, cornerRadius: CGFloat = 8) {
        self.candidates = candidates
        self.size = size
        self.cornerRadius = cornerRadius
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(uiColor: .tertiarySystemFill))

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .transition(.opacity.animation(.easeInOut(duration: 0.22)))
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: max(16, (size ?? 120) * 0.30), weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .modifier(OptionalSquareFrame(size: size))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: candidates) {
            guard !candidates.isEmpty else {
                image = nil
                return
            }
            if let cached = ImageCache.shared.cachedImage(for: candidates) {
                image = cached
                return
            }
            image = await ImageCache.shared.loadImage(from: candidates)
        }
    }
}

private struct OptionalSquareFrame: ViewModifier {
    let size: CGFloat?

    func body(content: Content) -> some View {
        if let size {
            content.frame(width: size, height: size)
        } else {
            content
        }
    }
}
