<p align="center">
  <img src="screenshots/banner.png" alt="Troona, an offline-first music player for Android" width="100%" />
</p>

<p align="center"><strong>A premium, offline-first music player for Android, with a glassmorphism interface inspired by iOS 17/18.</strong></p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white">
  <img alt="CI" src="https://github.com/donfreddy/troona-music/actions/workflows/ci.yml/badge.svg">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-yellow.svg">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android-blue">
  <img alt="XERJ Corpus Hub contributor" src="https://hub.xerj.org/contributors/donfreddy/badge.svg" />
</p>

<p align="center">
  <a href="#download">Download</a> •
  <a href="#screenshots">Screenshots</a> •
  <a href="#features">Features</a> •
  <a href="#roadmap">Roadmap</a> •
  <a href="#getting-started">Getting started</a> •
  <a href="#contributing">Contributing</a> •
  <a href="#privacy">Privacy</a>
</p>

Troona plays the music already on your phone. No account, no streaming catalogue, no ads, no analytics. Playing, browsing and searching your music need no connection. The four online lookups it can make (artist and album bios, their photos, song lyrics, the update check) are off by default, each with its own switch.

## Download

<p align="center">
   <a href="https://github.com/donfreddy/troona-music/releases/latest"><img src="assets/images/github-download.svg"  alt="Download Troona from GitHub Releases"></a>
  &nbsp; &nbsp;
  <a href="https://www.openapk.net/troona/com.donfreddy.troona/"><img src="assets/images/openapk.svg" alt="Get Troona on OpenAPK"></a>
</p>

Troona is distributed as APKs on [GitHub Releases](https://github.com/donfreddy/troona-music/releases/latest). Most recent phones need `app-arm64-v8a-release.apk`; older 32-bit phones take `app-armeabi-v7a-release.apk`, and emulators `app-x86_64-release.apk`. Android 7.0 or later. It is not on Google Play or the App Store yet; you can also [build it from source](#getting-started).

## Screenshots

https://github.com/user-attachments/assets/f2fe1340-86ac-49a2-a819-0ad3e520c172

<table>
  <tr>
    <td align="center"><img src="screenshots/now-playing.jpg" width="200" alt="Now Playing"><br><sub>Your music, in its own colours</sub></td>
    <td align="center"><img src="screenshots/lyrics.jpg" width="200" alt="Synced lyrics"><br><sub>Synced lyrics, line by line</sub></td>
    <td align="center"><img src="screenshots/equalizer.jpg" width="200" alt="Equalizer"><br><sub>Shape the sound with a finger</sub></td>
    <td align="center"><img src="screenshots/your-listening.jpg" width="200" alt="Your listening"><br><sub>Your listening, week by week</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="screenshots/home.jpg" width="200" alt="Home"><br><sub>Back to your music in one tap</sub></td>
    <td align="center"><img src="screenshots/album.jpg" width="200" alt="Album"><br><sub>Albums that feel like records</sub></td>
    <td align="center"><img src="screenshots/smart-playlist.jpg" width="200" alt="Smart playlist editor"><br><sub>Playlists that build themselves</sub></td>
    <td align="center"><img src="screenshots/selection.jpg" width="200" alt="Picking several songs"><br><sub>Pick, queue, done</sub></td>
  </tr>
</table>

## Features

**Playback**

- Gapless, with lock screen and notification controls, and a home screen widget on Android
- Crossfade, off by default; on Android it can follow the music, so that the next song comes in where the last one really ends
- Even out volume (Android, off by default): louder songs turned down to one level, albums keeping their own dynamics
- Equalizer (Android): one curve you draw with a finger, presets and your own profiles
- Up next: the songs you queue stay ahead of the album or playlist playing
- Synced or plain lyrics, from your own `.lrc` files or an online search
- Sleep timer and playback speed
- Plays a song of your library when you open its file from another app (Android)

**Library**

- Songs, albums and artists read from the phone (MP3, M4A, AAC, FLAC, WAV, OGG, Opus), leaving out the folders you choose
- Song and album info you can correct in Troona, your files never written to
- Playlists, smart playlists built from rules, and a monthly Replay of your most played songs
- Search, and actions on several songs at once

**Your listening and your data**

- Listening time, top songs, top albums and top artist of any week or month, shareable as an image
- Backups of what you choose, restorable on another phone; on Android, automatic ones too, in a folder you pick

**Look**

- Glass surfaces and backgrounds in the colours of the cover playing, seven accent colours, a black background
- Three levels of glass, picked for the phone or by you
- Dark, portrait, in English and French

[`CHANGELOG.md`](CHANGELOG.md) says what each release brought.

## Roadmap

- [ ] Google Play release
- [ ] iOS release (the project has an iOS target, but no iOS build has been released)
- [ ] Languages beyond English and French
- [ ] Lyrics read from the audio files' own tags

Known faults and smaller ideas are in [`BACKLOG.md`](BACKLOG.md). Yours go to [Issues](https://github.com/donfreddy/troona-music/issues).

## Tech stack

| Layer                | Choice                         | Why                                                                          |
|----------------------|--------------------------------|------------------------------------------------------------------------------|
| UI                   | Flutter, Dart 3                | One codebase, and full control over the drawing of glass                     |
| State management     | `flutter_bloc`                 | Predictable states that tests can drive                                      |
| Database             | `isar_plus`                    | A typed Dart schema and fast reads, with no SQL for a local-only app         |
| Audio engine         | `just_audio`, `audio_service`  | Gapless playback and system media controls, kept behind `AudioServicePort`   |
| File scanning        | `on_audio_query_pluse`         | Reads Android's MediaStore; its Android part is patched to ask for audio only |
| Colours of the cover | `palette_generator_master`     | Finds the main colours of an image                                           |
| Dependency injection | `get_it`, registered by hand   | One file to read, no generated wiring                                        |
| Navigation           | `go_router`                    | One navigator per tab, and the player as a full screen above them            |

## Getting started

You need:

- Flutter 3.44 or later, with Dart 3.13, as `pubspec.lock` asks (development and CI use Flutter 3.47.5);
- a device or an emulator with Android 7.0 (API 24) or later, and audio files on it. The iOS target is set to iOS 13.

```bash
git clone https://github.com/donfreddy/troona-music.git
cd troona-music
flutter pub get
flutter run
```

On Android, debug and profile builds install as Troona Dev, next to the release app and with their own data.

```bash
flutter analyze                                             # Static analysis
flutter test                                                # Every test
flutter test test/unit/player/queue_test.dart               # One test file
flutter gen-l10n                                            # After changing a text
dart run build_runner build                                 # After changing an Isar collection
```

Where things are:

```text
lib/
├── core/        # Dependency injection, database, router, theme, utilities
├── features/    # One folder per feature: domain/, data/, presentation/
├── services/    # What belongs to no page: library scan, play history, audio start-up
├── shared/      # Widgets used by several features
└── l10n/        # The app's texts, in English and French
packages/troona_widget/                     # Plugin behind the home screen widget
third_party/on_audio_query_plus_android/    # The patched scanning plugin
test/            # unit/, widget/ and their shared helpers
```

[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) explains how the parts work and why they are built that way.

Permissions are declared in [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml) and [`Info.plist`](ios/Runner/Info.plist). On Android 13 and later Troona asks for audio files only; earlier versions have a single permission for all shared files.

## Contributing

Bug reports, fixes, translations and well-scoped features are welcome. [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md) covers the setup, the conventions and what a review looks for. Everyone taking part follows the [Code of Conduct](docs/CODE_OF_CONDUCT.md).

## Design credit

Troona's glassmorphism direction started from a concept by **[Shimon Bar Yacov](https://www.behance.net/shimon-bar-yacov)**, Product Design Director at [AmazingUI](https://amazingui.com), published on [Behance](https://www.behance.net/gallery/233232089/Music-App-Modern-Music-Player-by-AmazingUI). Only a handful of screens were ever published there, as a concept, not a shipped product. Everything behind them, including every screen beyond the first few, the architecture, the audio engine and the entire codebase, is original work built from scratch for this repository.

## Privacy

Your library, likes, playlists and listening history stay on your phone. The [privacy policy](docs/privacy-policy.md) says what each online lookup sends, and to whom.

## License

Distributed under the **MIT License**. See [`LICENSE`](LICENSE) for details.
