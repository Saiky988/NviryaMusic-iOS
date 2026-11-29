<p align="center">
  <img src="./assets/icon.png" alt="Nvirya Music icon" width="128" height="128" />
</p>

<div align="center">

  <sub><b>Nvirya Music</b> — A native, Apple Music-inspired open-source music streaming client for iOS 16+. Built 100% in SwiftUI with zero third-party dependencies, 60fps synced lyrics, and optional self-hosted cloud sync.</sub>
  <br/>

  <p align="center">
    <a href="https://github.com/Saiky988/NviryaMusic-iOS/releases">
      <img src="https://img.shields.io/badge/Swift-6.4+-000000?style=flat&logo=swift&logoColor=white" alt="Swift">
    </a>
  </p>

</div>

> [!NOTE]
> Nvirya Music is actively developed and local-first. No account is required to search, stream, read synced lyrics, or manage playlists — signing in is completely optional.

**Official Website:** [nvirya.com](https://nvirya.com)

---

## Highlights

- **100% Native SwiftUI & AVFoundation**: Zero external Swift packages or CocoaPods. Lightweight, fast, and follows system Light & Dark Mode seamlessly.
- **Full YouTube Music Catalog**: Home with mood filter chips & Quick Picks, Discover (Charts, New Releases, Moods & Genres, Music Videos), multi-filter Search (Songs, Albums, Artists, Playlists), and full Album & Artist pages.
- **60fps Synced Lyrics**: Word-by-word liquid sweep, line-by-line focus, optional Depth Focus scaling, sequential 3-dot intro countdown, and per-track sync offset controls (`±0.25s` / `±0.5s`) persisted locally.
- **Immersive Now Playing**: Full-Bleed or Floating Card artwork layouts, beat-reactive ambient backdrop, HD artwork upscaling (`maxresdefault` / `1080p`), Lock Screen & Control Center integration, Sleep Timer with smooth 5-second fade-out, and custom playlist covers via `PhotosPicker`.
- **Optional Nvirya Cloud Sync**: Sync favorites, playlists, saved albums, listening history, and lyrics offsets across devices with Keychain-backed sessions and QR / `NVIR-XXXX` quick pairing.

---

## How to Install

1. Open the [latest release](https://github.com/Saiky988/NviryaMusic-iOS/releases/latest) on your iPhone.
2. Download **`NviryaMusic-unsigned.ipa`**.
3. Sideload the `.ipa` using your preferred iOS signing tool:

| Method | Best For |
|---|---|
| **TrollStore** | Permanent install without 7-day resigning (supported iOS versions) |
| **SideStore / AltStore** | Standard non-jailbroken iPhones using a free Apple ID |
| **LiveContainer / Feather / ESign** | Users with a developer or distribution certificate |

4. Launch **Nvirya Music** and start listening immediately — no sign-in required.

> [!TIP]
> Only download builds from the official [GitHub Releases](https://github.com/Saiky988/NviryaMusic-iOS/releases) page of `Saiky988/NviryaMusic-iOS` or [nvirya.com](https://nvirya.com).

> [!NOTE]
> Requires **iOS 16.0 or newer**. Portrait-locked for consistent one-handed playback ergonomics.

---

## FAQ

**Q: Do I need an account to use Nvirya Music?**

A: No. Nvirya Music is strictly local-first. Streaming, synced lyrics, favorites, custom playlists, and history all work locally on your iPhone without signing in. Creating an optional Nvirya ID only enables cloud backup and cross-device sync (using a username and password — no email required).

**Q: Lyrics are slightly ahead or behind on a Music Video with a long intro — how do I fix it?**

A: Open the **Lyrics** panel and tap the **timer** icon in the top bar. You can nudge lyrics in `0.25s` or `0.5s` increments, and your adjustment is automatically saved for that specific track.

**Q: How do I change a playlist's cover photo?**

A: Open any custom playlist in **Library -> Playlists** and tap the cover artwork (camera badge) to pick an image directly from your iPhone Photo Library.

**Q: Why is the app built with zero third-party dependencies?**

A: Keeping the entire app pure Apple frameworks (`SwiftUI`, `AVFoundation`, `MediaPlayer`, `PhotosUI`, `CoreImage`, `Security`) keeps binary size minimal, avoids dependency breakage across Xcode upgrades, and makes CI builds fast and reproducible.

**Q: Can I contribute?**

A: Yes! Pull requests and bug reports are always welcome. See [Contributing](#contributing).

---

## How to Build It Yourself

### Requirements

- macOS with **Xcode 15+** (tested on `macos-latest` CI with XcodeGen)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Steps

```bash
git clone https://github.com/Saiky988/NviryaMusic-iOS.git
cd NviryaMusic-iOS
xcodegen generate
open NviryaMusic.xcodeproj
```

1. Select your development team under **Signing & Capabilities** in Xcode (or build unsigned via CLI).
2. Run on a physical iPhone (`iOS 16.0+`) or iOS Simulator.

### Build Unsigned IPA via CLI

```bash
xcodegen generate
xcodebuild -project NviryaMusic.xcodeproj \
  -scheme NviryaMusic \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build
```

---

## Contributing

1. Fork the repository and create a focused branch (`fix/...` or `feat/...`).
2. Keep the project **zero third-party dependencies** and iOS 16.0+ compatible.
3. Verify UI changes in both Light Mode and Dark Mode and include screenshots in your PR.
4. Open a pull request or report bugs in [Issues](https://github.com/Saiky988/NviryaMusic-iOS/issues) with your iOS version, device model, and reproduction steps.

---

## Disclaimer

Nvirya Music is an independent, open-source project created for personal and educational use. It is provided as is, without warranty of any kind.

- Nvirya Music is completely free and non-commercial.
- We deeply respect artists, musicians, and creators — please consider supporting them directly or subscribing to official streaming services.
- This project is **not affiliated with, endorsed by, or sponsored by** Apple, YouTube, YouTube Music, Google, LRCLIB, Musixmatch, or any third-party service. All trademarks belong to their respective owners.
- Nvirya Music does not host or distribute copyrighted audio; streams and metadata are fetched directly from public upstream endpoints on demand.

---

## Credits & Acknowledgements

Nvirya Music is built from scratch in native SwiftUI for iOS, inspired by and grateful to the open-source music community:

- **[Mochy Music](https://github.com/realidkroo/Mochy-Music)** by [realidkroo](https://github.com/realidkroo) — Huge thanks and respect to the original Android project that sparked the vision, spirit, and community-first philosophy behind this iOS client.
- **[LRCLIB](https://github.com/tranxuanthang/lrclib)** by [tranxuanthang](https://github.com/tranxuanthang) ([lrclib.net](https://lrclib.net)) — Open-source synchronized LRC lyrics API.
- **[SimpMusic](https://github.com/maxrave-dev/SimpMusic)** by [maxrave-dev](https://github.com/maxrave-dev) — Synced & rich-sync lyrics API provider.
- **[Metrolist](https://github.com/mostafaalagamy/Metrolist)**, **[ViviMusic](https://github.com/vivizzz007/vivi-music)**, **[ArchiveTune](https://github.com/rukamori/ArchiveTune)**, and **[RiMusic](https://github.com/fast4x/RiMusic)** — Pioneers of the open-source YouTube Music & InnerTube ecosystem.

---

<div align="center">
  <sub>Built by <b>Tuấn Khang (@Saiky988)</b> · <a href="https://nvirya.com">nvirya.com</a></sub>
</div>
