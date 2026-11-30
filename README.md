<div align="center">
  <img src="assets/images/zunify_logo.png" alt="Zunify Logo" width="110" />
  <h1>Zunify</h1>
  <p><strong>Open-Source Standalone Audiophile & Aesthetic Android Music Player</strong></p>

  <p>
    <a href="https://github.com/Irfans128/zunify-apk/releases/latest">
      <img src="https://img.shields.io/badge/Version-v3.0.0-crimson?style=flat-square" alt="Version" />
    </a>
    <img src="https://img.shields.io/badge/Platform-Android%207.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Platform" />
    <img src="https://img.shields.io/badge/Flutter-3.24-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="License" />
    </a>
  </p>
</div>

---

## Overview

**Zunify** is an open-source, standalone Android music player written from scratch in **Flutter / Dart** with native Kotlin Android DSP bridges. Built for audiophile fidelity, fluid 90/120Hz visual polish, and zero login friction, it combines hybrid Lossless/Hi-Res FLAC & YouTube Music streaming, dual-deck DJ Automix transitions, synced duet lyrics with 4-tier Indonesian translation, and private offline storage.

## Key Features

- **3 Full Visual Identities (Studio Tema)** — Switch seamlessly between **Liquid Glass** (optical refraction + matte micro-grain + Hero cover transitions), **Neo-Brutalism**, and **Classic iPod** (interactive Click Wheel + minimalist white lyrics screen).
- **Hybrid Lossless & Hi-Res 24-bit FLAC Engine** — Stream & download up to **24-bit/96–192kHz Hi-Res FLAC (MPEG-DASH)** and **16-bit/44.1kHz CD Lossless FLAC** via public Monochrome/HiFi instances, with instant zero-error auto-fallback to **YouTube Music High Quality (AAC/Opus)**.
- **True Dual-Deck Overlapping Automix Crossfade** — Pre-cues the next track onto a second standby `AudioPlayer` deck and blends outgoing/incoming tracks simultaneously using an equal-power cosine/sine DJ curve before swapping decks with zero glitch.
- **Pro Audiophile DSP Controls** — Native Android 5-band Hardware **Equalizer**, **Bass Boost**, **3D Virtualizer**, **Skip Silence**, **Audio Normalization (`LoudnessEnhancer`)**, **Speed & Pitch Studio**, and **Android 14+ Bit-Perfect USB DAC** (`AudioMixerAttributes.MIXER_BEHAVIOR_BIT_PERFECT`).
- **7-Source Synced Duet Lyrics & 4-Tier Translator** — Races 7 lyric sources in parallel with Spotify/Apple Music-style 2-side duet alignment (`v1` left / `v2` right), word-level karaoke highlights, and a rate-limit-resilient 4-server Indonesian translator.
- **Private Offline Vault & Playlist Studio** — 2-column cover grid, Pin/Rename/Sort, 1-tap **Download Entire Playlist**, Spotify/YouTube Music playlist import, and offline `.flac` / `.m4a` + synced lyrics vault.
- **Share Card Studio & Weekly Rapot** — Export 3x HD lyric cards (including Minimalist White & Polaroid 9:16) or 9:16 MP4 story videos with audio, plus weekly listening summaries.

## Download

Get the latest release directly from the [Releases](https://github.com/Irfans128/zunify-apk/releases/latest) page:

| Variant | Recommended For |
| :--- | :--- |
| **`Lite-arm64`** | Modern 64-bit Android devices (smaller size, optimized for `arm64-v8a`) |
| **`Universal`** | All Android architectures (`arm64-v8a`, `armeabi-v7a`, `x86_64`) |

## Build From Source & Signing Security

### Cloud Build (GitHub Actions)
Release signing credentials are read from environment variables / GitHub Secrets so no private secrets need to live in source code:
- `ZUNIFY_KEYSTORE_BASE64` — Base64-encoded PKCS12/JKS release keystore
- `ZUNIFY_STORE_PASSWORD`, `ZUNIFY_KEY_ALIAS`, `ZUNIFY_KEY_PASSWORD` — Keystore credentials
- `FCM_SERVICE_ACCOUNT_JSON` — Firebase Admin Service Account JSON (used exclusively server-side in GitHub Actions, never bundled in client APKs)

### Local Build
Ensure Flutter SDK (`>= 3.24.0`) and Android SDK are configured, then run:
```bash
flutter pub get
flutter build apk --release --split-per-abi
```

## Open-Source Credits & Acknowledgements

Zunify is built from scratch in Flutter and gratefully integrates open-source libraries and public community APIs:
- **Audio & Media:** [just_audio](https://pub.dev/packages/just_audio) (ExoPlayer / Media3), [audio_service](https://pub.dev/packages/audio_service), [Monochrome](https://github.com/monochrome-music/monochrome) community HiFi instance registry, and YouTube Music InnerTube.
- **Lyrics & Translation:** [LRCLIB](https://lrclib.net), [BetterLyrics](https://lyrics-api.boidu.dev), [LyricsPlus](https://lyricsplus.binimum.org), [SimpMusic Lyrics](https://github.com/maxrave-dev/SimpMusic), [LRC.red](https://lrc.red), NetEase Cloud Music, and [MyMemory](https://mymemory.translated.net).
- **UI & Utilities:** [Flutter](https://flutter.dev), [Provider](https://pub.dev/packages/provider), [Google Fonts](https://pub.dev/packages/google_fonts), [cached_network_image](https://pub.dev/packages/cached_network_image), and [palette_generator](https://pub.dev/packages/palette_generator).

## License

Distributed under the **MIT License**. See [LICENSE](LICENSE) for full details.

---

<div align="center">
  <sub>Crafted with ❤️ by <strong>Fannz</strong> (<code>com.fannz.zunify</code>)</sub>
</div>
