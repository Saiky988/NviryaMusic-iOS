import SwiftUI

struct RecapStatsView: View {
    @EnvironmentObject private var stats: ListeningStatsStore
    @EnvironmentObject private var account: AccountManager
    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    @State private var period: RecapPeriod = .month
    @State private var isCardFlipped: Bool = false

    private var summary: RecapSummary {
        stats.summary(for: period)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Picker("Period", selection: $period) {
                        ForEach(RecapPeriod.allCases) { p in
                            Text(p.title).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    // 3D Flip-able Nvirya Listener ID Card
                    listenerIDCard
                        .padding(.horizontal, 20)

                    // 4 Key Metric Tiles
                    metricsGrid
                        .padding(.horizontal, 20)

                    // 7-Day Listening Activity Chart
                    dailyActivityChart
                        .padding(.horizontal, 20)

                    // Top Songs
                    if !summary.topTracks.isEmpty {
                        topTracksSection
                    }

                    // Top Artists
                    if !summary.topArtists.isEmpty {
                        topArtistsSection
                    }
                }
                .padding(.bottom, 32)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Listening Recap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                }
            }
        }
        .tint(Brand.accent)
    }

    // MARK: - 3D Flip-able Listener ID Card

    private var listenerIDCard: some View {
        let userName = account.currentUser?.displayName ?? "Nvirya Listener"
        let handle = account.currentUser.map { "@\($0.username)" } ?? "Local Profile"
        let topArtistName = summary.topArtists.first?.artist ?? "Start listening"

        return ZStack {
            // Front Face
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("NVIRYA LISTENER ID")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.white.opacity(0.75))
                    Spacer()
                    Text(period.title.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }

                HStack(spacing: 14) {
                    if let avatar = account.currentUser?.avatarURL, let url = URL(string: avatar) {
                        ArtworkImageView(candidates: [url], size: 54, cornerRadius: 27)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.45), lineWidth: 1.5))
                    } else {
                        Circle()
                            .fill(Color.white.opacity(0.20))
                            .frame(width: 54, height: 54)
                            .overlay(
                                Image(systemName: "waveform")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(Color.white)
                            )
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(userName)
                            .font(.title3.bold())
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text(handle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    Spacer()
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("TOP ARTIST")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.65))
                        Text(topArtistName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("LISTENING TIME")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.65))
                        Text("\(summary.totalMinutes) min")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color.white)
                    }
                }
            }
            .padding(20)
            .background(
                LinearGradient(
                    colors: [Brand.accent, Color(red: 0.08, green: 0.16, blue: 0.48)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .opacity(isCardFlipped ? 0 : 1)

            // Back Face
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("TOP TRACKS")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.white.opacity(0.75))
                    Spacer()
                    Text("\(summary.streakDays)d Streak")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }

                if summary.topTracks.isEmpty {
                    Text("Play some tracks to generate your personal Nvirya Recap.")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.82))
                        .padding(.vertical, 20)
                } else {
                    ForEach(Array(summary.topTracks.prefix(3).enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 10) {
                            Text("#\(idx + 1)")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.7))
                                .frame(width: 24, alignment: .leading)
                            Text(item.track.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                            Spacer()
                            Text("\(item.plays)x")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.75))
                        }
                    }
                }

                Spacer(minLength: 4)

                Text("Tap card to flip")
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.6))
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.10, green: 0.12, blue: 0.22), Color(red: 0.05, green: 0.07, blue: 0.14)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            .opacity(isCardFlipped ? 1 : 0)
        }
        .shadow(color: Brand.accent.opacity(0.28), radius: 14, y: 6)
        .rotation3DEffect(.degrees(isCardFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .onTapGesture {
            Haptics.light()
            withAnimation(.spring(response: 0.48, dampingFraction: 0.80)) {
                isCardFlipped.toggle()
            }
        }
    }

    // MARK: - Metrics Grid

    private var metricsGrid: some View {
        HStack(spacing: 10) {
            statTile(value: "\(summary.totalPlays)", label: "Plays")
            statTile(value: "\(summary.totalMinutes)", label: "Minutes")
            statTile(value: "\(summary.uniqueTracks)", label: "Tracks")
            statTile(value: "\(summary.streakDays)d", label: "Streak")
        }
    }

    private func statTile(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(Color.primary)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 7-Day Activity Bar Chart

    private var dailyActivityChart: some View {
        let maxMins = max(1, summary.dailyPoints.map(\.minutes).max() ?? 1)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Last 7 Days (Minutes)")
                .font(.headline)
                .foregroundStyle(Color.primary)

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(summary.dailyPoints) { pt in
                    VStack(spacing: 6) {
                        Text(pt.minutes > 0 ? "\(pt.minutes)" : "")
                            .font(.system(size: 9, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(height: 12)

                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(pt.minutes > 0 ? Brand.accent : Color(uiColor: .secondarySystemFill))
                            .frame(height: max(6, CGFloat(pt.minutes) / CGFloat(maxMins) * 90))

                        Text(pt.label)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 132, alignment: .bottom)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Top Tracks

    private var topTracksSection: some View {
        let topItems = Array(summary.topTracks.prefix(8))
        let allTracks = summary.topTracks.map(\.track)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Top Tracks")
                .font(.headline)
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 20)

            VStack(spacing: 0) {
                ForEach(Array(topItems.enumerated()), id: \.element.id) { idx, item in
                    topTrackRow(
                        rank: idx + 1,
                        item: item,
                        allTracks: allTracks,
                        showDivider: idx < topItems.count - 1
                    )
                }
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private func topTrackRow(rank: Int, item: RankedTrackStat, allTracks: [Track], showDivider: Bool) -> some View {
        Button {
            Haptics.light()
            player.play(track: item.track, inQueue: allTracks)
        } label: {
            HStack(spacing: 12) {
                Text("\(rank)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(Brand.accent)
                    .frame(width: 22)

                ArtworkImageView(candidates: item.track.highResArtworkCandidates, size: 44, cornerRadius: 8)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.track.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(item.track.artist)
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(item.plays) plays")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(Color.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if showDivider {
            Divider().padding(.leading, 78)
        }
    }

    // MARK: - Top Artists

    private var topArtistsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Top Artists")
                .font(.headline)
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(summary.topArtists) { artist in
                        VStack(spacing: 6) {
                            ArtworkImageView(
                                candidates: ArtworkURLHelper.highResCandidates(from: artist.thumbnailURL),
                                size: 72,
                                cornerRadius: 36
                            )
                            Text(artist.artist)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                                .frame(width: 82)
                            Text("\(artist.plays) plays")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
}
