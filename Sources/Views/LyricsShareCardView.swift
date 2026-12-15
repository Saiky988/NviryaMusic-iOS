import SwiftUI
import UIKit

enum LyricsCardTheme: String, CaseIterable, Identifiable {
    case accentBlue
    case midnight
    case obsidian
    case lightPaper

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accentBlue: return "Nvirya Blue"
        case .midnight: return "Midnight"
        case .obsidian: return "OLED Black"
        case .lightPaper: return "Paper"
        }
    }

    var bgColors: [Color] {
        switch self {
        case .accentBlue: return [Brand.accent, Color(red: 0.08, green: 0.16, blue: 0.48)]
        case .midnight: return [Color(red: 0.14, green: 0.15, blue: 0.25), Color(red: 0.06, green: 0.07, blue: 0.12)]
        case .obsidian: return [Color(white: 0.08), Color.black]
        case .lightPaper: return [Color(white: 0.97), Color(white: 0.91)]
        }
    }

    var primaryInk: Color {
        self == .lightPaper ? Color(white: 0.10) : Color.white
    }

    var secondaryInk: Color {
        self == .lightPaper ? Color(white: 0.42) : Color.white.opacity(0.72)
    }
}

struct LyricsShareCardView: View {
    let track: Track
    let lines: [LyricLine]

    @Environment(\.dismiss) private var dismiss
    @State private var selectedIds: Set<Int> = []
    @State private var cardTheme: LyricsCardTheme = .accentBlue
    @State private var shareImage: UIImage?
    @State private var showShareSheet: Bool = false

    private var selectedLines: [LyricLine] {
        let picked = lines.filter { selectedIds.contains($0.id) }
        if picked.isEmpty {
            return Array(lines.prefix(2))
        }
        return picked
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Live Card Preview
                cardContent
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                    .padding(.bottom, 12)

                // Theme Picker
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LyricsCardTheme.allCases) { theme in
                            let active = cardTheme == theme
                            Button {
                                Haptics.light()
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    cardTheme = theme
                                }
                            } label: {
                                Text(theme.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(active ? Color.white : Color.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        active ? Brand.accent : Color(uiColor: .secondarySystemFill),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 10)

                Divider()

                // Select up to 4 lyric lines
                List {
                    Section {
                        ForEach(lines) { line in
                            let isSelected = selectedIds.contains(line.id)
                            Button {
                                Haptics.light()
                                if isSelected {
                                    selectedIds.remove(line.id)
                                } else if selectedIds.count < 4 {
                                    selectedIds.insert(line.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? Brand.accent : Color.secondary)
                                    Text(line.text)
                                        .font(.subheadline)
                                        .foregroundStyle(Color.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("Select up to 4 lines (\(selectedIds.count)/4)")
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("Share Lyrics Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        exportCard()
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(Brand.accent)
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let img = shareImage {
                    ShareSheet(activityItems: [img])
                }
            }
            .onAppear {
                if selectedIds.isEmpty {
                    for line in lines.prefix(2) {
                        selectedIds.insert(line.id)
                    }
                }
            }
        }
        .tint(Brand.accent)
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ArtworkImageView(candidates: track.highResArtworkCandidates, size: 42, cornerRadius: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(cardTheme.primaryInk)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(cardTheme.secondaryInk)
                        .lineLimit(1)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(selectedLines) { line in
                    Text(line.text)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(cardTheme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)

            HStack {
                Image(systemName: "waveform")
                    .font(.caption2.weight(.bold))
                Text("NVIRYA MUSIC")
                    .font(.caption2.weight(.bold))
                    .tracking(1.0)
                Spacer()
            }
            .foregroundStyle(cardTheme.secondaryInk)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: cardTheme.bgColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 12, y: 6)
    }

    @MainActor
    private func exportCard() {
        Haptics.medium()
        let renderView = cardContent
            .frame(width: 360)
            .padding(16)
            .background(Color.clear)
        let renderer = ImageRenderer(content: renderView)
        renderer.scale = 3.0
        if let image = renderer.uiImage {
            shareImage = image
            showShareSheet = true
        }
    }
}
