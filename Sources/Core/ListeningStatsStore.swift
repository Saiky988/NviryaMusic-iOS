import Foundation
import SwiftUI

enum RecapPeriod: String, CaseIterable, Identifiable {
    case week
    case month
    case allTime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: return "7 Days"
        case .month: return "30 Days"
        case .allTime: return "All Time"
        }
    }

    var days: Int? {
        switch self {
        case .week: return 7
        case .month: return 30
        case .allTime: return nil
        }
    }
}

struct ListeningEventRecord: Codable, Identifiable {
    let id: String
    let trackId: String
    let title: String
    let artist: String
    let thumbnailURL: String?
    let durationSeconds: Int
    let playedAt: Date
}

struct RankedTrackStat: Identifiable {
    var id: String { track.id }
    let track: Track
    let plays: Int
    let minutes: Int
}

struct RankedArtistStat: Identifiable {
    var id: String { artist }
    let artist: String
    let thumbnailURL: String?
    let plays: Int
    let minutes: Int
}

struct DailyListeningPoint: Identifiable {
    let id: String
    let label: String
    let minutes: Int
}

struct RecapSummary {
    let totalPlays: Int
    let totalMinutes: Int
    let uniqueTracks: Int
    let uniqueArtists: Int
    let streakDays: Int
    let topTracks: [RankedTrackStat]
    let topArtists: [RankedArtistStat]
    let dailyPoints: [DailyListeningPoint]
}

@MainActor
final class ListeningStatsStore: ObservableObject {
    @Published private(set) var events: [ListeningEventRecord] = []

    var onScrobble: ((ListeningEventRecord) -> Void)?

    private let fileURL: URL
    private var lastRecordedTrackId: String?
    private var lastRecordedDate: Date = .distantPast

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.fileURL = docs.appendingPathComponent("nvirya_listening_stats_v1.json")
        load()
    }

    func recordPlay(track: Track) {
        let now = Date()
        if lastRecordedTrackId == track.id && now.timeIntervalSince(lastRecordedDate) < 25 {
            return
        }
        lastRecordedTrackId = track.id
        lastRecordedDate = now

        let record = ListeningEventRecord(
            id: UUID().uuidString,
            trackId: track.id,
            title: track.title,
            artist: track.artist,
            thumbnailURL: track.thumbnailURL,
            durationSeconds: max(60, track.durationSeconds ?? 180),
            playedAt: now
        )
        events.insert(record, at: 0)
        if events.count > 2500 {
            events = Array(events.prefix(2500))
        }
        save()
        onScrobble?(record)
    }

    func summary(for period: RecapPeriod) -> RecapSummary {
        let now = Date()
        let filtered: [ListeningEventRecord]
        if let days = period.days,
           let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: now) {
            filtered = events.filter { $0.playedAt >= cutoff }
        } else {
            filtered = events
        }

        var totalSeconds = 0
        var trackBuckets: [String: (record: ListeningEventRecord, plays: Int, seconds: Int)] = [:]
        var artistBuckets: [String: (thumb: String?, plays: Int, seconds: Int)] = [:]

        for ev in filtered {
            let secs = max(60, ev.durationSeconds)
            totalSeconds += secs

            if var cur = trackBuckets[ev.trackId] {
                cur.plays += 1
                cur.seconds += secs
                trackBuckets[ev.trackId] = cur
            } else {
                trackBuckets[ev.trackId] = (ev, 1, secs)
            }

            let artistName = ev.artist.isEmpty ? "Unknown Artist" : ev.artist
            if var cur = artistBuckets[artistName] {
                cur.plays += 1
                cur.seconds += secs
                artistBuckets[artistName] = cur
            } else {
                artistBuckets[artistName] = (ev.thumbnailURL, 1, secs)
            }
        }

        let topTracks = trackBuckets.values
            .sorted { $0.plays != $1.plays ? $0.plays > $1.plays : $0.seconds > $1.seconds }
            .prefix(10)
            .map { bucket in
                RankedTrackStat(
                    track: Track(
                        id: bucket.record.trackId,
                        title: bucket.record.title,
                        artist: bucket.record.artist,
                        durationSeconds: bucket.record.durationSeconds,
                        thumbnailURL: bucket.record.thumbnailURL
                    ),
                    plays: bucket.plays,
                    minutes: max(1, bucket.seconds / 60)
                )
            }

        let topArtists = artistBuckets
            .sorted { $0.value.plays != $1.value.plays ? $0.value.plays > $1.value.plays : $0.value.seconds > $1.value.seconds }
            .prefix(8)
            .map { key, val in
                RankedArtistStat(
                    artist: key,
                    thumbnailURL: val.thumb,
                    plays: val.plays,
                    minutes: max(1, val.seconds / 60)
                )
            }

        // Daily bar series for last 7 days
        let cal = Calendar.current
        let dayFmt = DateFormatter()
        dayFmt.dateFormat = "EEE"
        let keyFmt = DateFormatter()
        keyFmt.dateFormat = "yyyy-MM-dd"

        var secondsByDay: [String: Int] = [:]
        for ev in events {
            let key = keyFmt.string(from: ev.playedAt)
            secondsByDay[key, default: 0] += max(60, ev.durationSeconds)
        }

        var dailyPoints: [DailyListeningPoint] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            if let date = cal.date(byAdding: .day, value: -offset, to: now) {
                let k = keyFmt.string(from: date)
                let mins = (secondsByDay[k] ?? 0) / 60
                dailyPoints.append(DailyListeningPoint(id: k, label: dayFmt.string(from: date), minutes: mins))
            }
        }

        // Consecutive day listening streak
        var streak = 0
        for offset in 0..<365 {
            guard let date = cal.date(byAdding: .day, value: -offset, to: now) else { break }
            let k = keyFmt.string(from: date)
            if (secondsByDay[k] ?? 0) > 0 {
                streak += 1
            } else if offset > 0 {
                break
            }
        }

        return RecapSummary(
            totalPlays: filtered.count,
            totalMinutes: totalSeconds / 60,
            uniqueTracks: trackBuckets.count,
            uniqueArtists: artistBuckets.count,
            streakDays: streak,
            topTracks: Array(topTracks),
            topArtists: Array(topArtists),
            dailyPoints: dailyPoints
        )
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([ListeningEventRecord].self, from: data) else {
            return
        }
        events = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(events) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
