import SwiftUI
import UIKit

struct ExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct TrackDownloadMenuItems: View {
    let track: Track
    let onExport: (URL) -> Void

    @EnvironmentObject private var downloads: DownloadManager

    var body: some View {
        let state = downloads.state(for: track.id)
        if downloads.isDownloaded(track.id) {
            Button {
                if let url = downloads.prepareExportURL(for: track.id) {
                    onExport(url)
                }
            } label: {
                Label("Save to Files", systemImage: "square.and.arrow.up")
            }

            Button(role: .destructive) {
                Haptics.light()
                downloads.removeDownload(trackId: track.id)
            } label: {
                Label("Remove Download", systemImage: "trash")
            }
        } else if state.isActive {
            Button(role: .destructive) {
                downloads.cancelDownload(trackId: track.id)
            } label: {
                let pctText = state.progressFraction.map { " (\(Int($0 * 100))%)" } ?? ""
                Label("Cancel Download\(pctText)", systemImage: "xmark.circle")
            }
        } else {
            Button {
                downloads.download(track: track)
            } label: {
                Label("Download", systemImage: "arrow.down.circle")
            }
        }
    }
}
