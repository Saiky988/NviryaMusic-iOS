# Nvirya Music (iOS)

Native Swift 5 + SwiftUI iOS port of Nvirya Music's core streaming, search, and synced-lyrics architecture.

## Highlights
- **InnerTube Engine (`Services/InnerTubeService.swift`)**: YouTube Music Home, Search, Live Suggestions, Radio/Up-Next queue, and native `.m4a` AAC / HLS audio stream resolution using `VISIONOS` -> `IOS` -> `IPADOS` -> `ANDROID_VR` -> `ANDROID_NO_SDK` fallback with automatic `403` URL refresh.
- **Synced Lyrics Engine (`Services/LyricsService.swift`)**: Sequential fallback across **LrcLib** -> **SimpMusic** -> **Musixmatch** with `[mm:ss.xx]` LRC parsing, real-time line highlight, and tap-to-seek.
- **Native Background Audio (`Core/AudioPlayerManager.swift`)**: `AVAudioSession` (`.playback`), `MPNowPlayingInfoCenter`, and `MPRemoteCommandCenter` Lock Screen & Control Center integration.
- **Apple Music Native UI**: System Light/Dark mode (plus manual override), translucent materials, floating MiniPlayer bar, and expandable NowPlaying sheet.

## Build & Sideload (GitHub Actions)
1. Push this repository to GitHub (`main` branch).
2. GitHub Actions (`.github/workflows/build-ipa.yml`) runs `xcodegen generate`, compiles an unsigned Release `.app`, and uploads `NviryaMusic-unsigned.ipa`.
3. Download the artifact and sign/install via **eSign**, **AltStore**, or **SideStore**.
