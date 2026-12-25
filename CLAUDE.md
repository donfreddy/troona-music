# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Troona is an offline player for the songs already on the phone, written in Flutter. Android is what ships; there is an iOS target, never released. No account and no server: the few online lookups are off by default.

Read next, in this order:

1. [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): how the parts fit together, and why.
2. [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md): setup, commits, tests, translations.
3. The doc comments of the classes you touch. They hold the details and the reasons: read them before you change a behaviour, and change them with it.

This file holds what a change easily gets wrong: the rules, the shared entry points and the traps. When a document and the code disagree on a fact, the code is right: fix the document in the same change. Code that breaks a rule is a fault to report, not an example.

## Commands

```bash
flutter pub get
flutter run
flutter analyze
flutter test                                   # Everything
flutter test test/unit/player/queue_test.dart  # One file
dart format lib test packages                  # CI fails on unformatted code
dart run build_runner build                    # After changing an Isar collection
flutter gen-l10n                               # After changing an .arb file
```

The files the last two write (`*.g.dart`, `app_localizations*.dart`) are committed.

## Where things are

| What                                                      | Where                                                         |
|-----------------------------------------------------------|---------------------------------------------------------------|
| A feature: `domain/`, `data/`, `presentation/`            | `lib/features/<name>/`                                        |
| What runs with no page: scan, play history, song analysis | `lib/services/`                                               |
| The tabs' shell, and what starts with it                  | `lib/app_shell.dart`                                          |
| Dependencies                                              | `lib/core/di/injection.dart`                                  |
| Routes                                                    | `lib/core/router/app_router.dart`                             |
| Colours, spacing, icons, glass                            | `lib/core/theme/`                                             |
| Shared widgets                                            | `lib/shared/widgets/`                                         |
| Texts                                                     | `lib/l10n/app_en.arb`, `lib/l10n/app_fr.arb`                  |
| Android: channels, song analysis, home screen widget      | `android/app/src/main/kotlin/com/donfreddy/troona/`           |
| The plugin that feeds the home screen widget              | `packages/troona_widget/`                                     |
| The patched scanning plugin                               | `third_party/on_audio_query_plus_android/`                    |
| Test doubles, the Isar host library, Roboto               | `test/helpers/`                                               |
| Known faults and ideas                                    | `BACKLOG.md`: take a line out with the change that settles it |

## Rules

- **Layers.** `domain/` is plain Dart: no widget, no plugin, nothing from `data/` or `presentation/`. No test checks it. The architecture guide lists the known exceptions: add none.
- **Audio.** Only the `data/adapters/` of `player` and `equalizer`, and `lib/services/audio/`, import `just_audio`, `audio_service` or `audio_session`. The rest goes through `AudioServicePort` and `EqualizerPort`.
- **Dependencies.** Register by hand in `injection.dart`. The `injectable` annotations left in the code generate nothing.
- **The songs' files.** Never write to them. A correction (`TrackEdit`) lives in the database.
- **Network.** Each lookup has its own switch, off by default and read again at each lookup. Only Check for updates now, a tap of the user, asks with its switch off. Restoring a backup never turns one on.
- **Texts.** `context.l10n`, with the key in both `.arb` files. No test compares them: a missing key shows in English.
- **Icons.** `AppIcons`, one entry per role, even when two roles share a glyph. `icon_sources_test.dart` refuses an icon pack named anywhere else; it does not check the roles.
- **Colours.** `context.colors`. The accent is the user's choice: read `context.colors.accent`, never `ColorPrimitives.accent` (lilac alone), and never keep it in a static or a const. Text and icons on an accent fill take `accentForeground`: white reads at 2.3:1 at best.
- **Playback position.** Listen to `PlayerBloc.progress`. It is not in the bloc's state, so nothing rebuilds several times a second.
- **Layout.** Dark and portrait only. Text follows the phone's font size and wraps; only a part of fixed height caps it, at `AppLayout.maxTextScale`. Check a page at 360 x 640 dp with the font at 1.3 and 2.0. A test that measures text loads Roboto (`loadRoboto`).
- **Motion.** When the phone asks for no animations, Flutter shortens each one to 5 % of its length, except those that repeat. A widget that repeats, or moves something large, reads `MediaQuery.disableAnimationsOf`: it drops the movement and keeps the fade.

## Interface: one entry point each

Use these, never Flutter's own sheets, dialogs, haptics or buttons. Nothing but a review enforces it.

| For                             | Use                                                                                                                                               |
|---------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------|
| A bottom sheet                  | `showGlassBottomSheet`                                                                                                                            |
| A menu of actions or options    | `showActionSheet` with `SheetAction`s. What opens it ticks with `AppHaptics.lightImpact()`, unless it is a `SettingsTile`, which already does     |
| A song's menu, an album's menu  | `showTrackActions`, `showAlbumActions`: they tick by themselves                                                                                   |
| A question, a message, a text   | `showConfirmDialog`, `showMessageDialog`, `showTextInputDialog`                                                                                   |
| A passing message               | `AppToast`                                                                                                                                        |
| A vibration                     | `AppHaptics` (its comment has the vocabulary). Playback ticks in `PlayerBloc`: its buttons add none                                               |
| A button                        | `AppButton`; icon alone, `AppIconButton`, or `GlassIconButton` for a glass circle                                                                 |
| Play and Shuffle of a list      | `PlayShuffleButtons`                                                                                                                              |
| A page's header                 | `GlassSliverHeader`, `AppBackButton` first. `AppBar` is for the three full-screen forms only                                                      |
| A cover, an artist              | `ArtworkImage` (decoded at the size shown, with a placeholder), `ArtistAvatar`                                                                    |
| A swipe that runs an action     | `SwipeActions`; on a song's row, `QueueSwipe`                                                                                                     |
| Queueing songs                  | `queueSong`, `queueSongs`                                                                                                                         |
| Opening an album or an artist   | `context.pushAlbum`, `context.pushArtist`; from a sheet or Now Playing, `pushDetailInTab`. A playlist, within its own tab: `context.pushPlaylist` |
| Albums and artists out of songs | `LibraryGrouping`                                                                                                                                 |
| Picking several songs           | `TrackSelectionScope`, around the list and its header, or the count and Select all never show                                                     |

Round means an artist, the covers of Now Playing, or the record that turns on an album page. Everywhere else a cover is a rounded square.

## The blur budget

A `BackdropFilter` costs a capture of what is behind it, so what counts is how many show and how large they are, not their sigma.

- **Two at rest, at most**: the page's header and the bottom bar. Now Playing already breaks this on Full, with three (the lens, the dock, its own bottom bar): add nothing to it.
- **A third for a modal sheet**, which stays a moment, and on Full only. `showGlassBottomSheet` decides with `GlassTheme.aboveGlass`: the sheet is opaque on the other qualities and below a `BlurBudgetSpent` (Now Playing, the content of every sheet). The State of `FullPlayerPage` sits above its own mark: a sheet opened from there passes `quality: GlassQuality.off`, as `showQueueSheet` does. `showActionSheet` takes no quality: open it from a context below the mark.
- Going back between two collapsed headers shows three on Full while the pages slide, on purpose.
- Put each one in a `RepaintBoundary`, never inside a builder that runs on the playback position.
- Its filter is `GlassFilter.of`, never a bare `ImageFilter.blur`. Glass that carries text takes a saturation of 1.25 and a dark tint, as `GlassTheme.bar` does. The default, 1.6, is for glass over artwork: under text it turns covers into stains.
- Blur what floats, never a card in scrolling content.

## Traps

**Player**

- After the mini player is dismissed (`PlayerIdle`), the engine still holds its old queue. Never edit it: `queueSong` and `queueSongs` play instead.
- A transition is planned as the next song is loaded, 15 s ahead. A setting changed after that counts from the transition after. Only turning crossfade off still cancels it.
- The analyses of edges and loudness start when the queue is published (a play, a pause, a new song), not when their setting is turned on.
- `EqualizerProbe` watches the first load of a launch only.

**Library and storage**

- `isar_plus` stores the public getters of a collection too. Put `@ignore` on a computed one, or the next `build_runner` adds it to the schema.
- A row stored before a field existed holds null for it, whatever its Dart type. Filter a flag with `.not().excludedEqualTo(true)`: `excludedEqualTo(false)` skips those rows.
- Changed tags need a rescan, never `TrackModel.link` over the stored rows. It works from MediaStore's own album ids, and the rows hold the joined ones.
- A missing artist is an empty string: show it with `context.artistName`.
- "A filter that would leave out every song is not applied" is written twice, in `ScanFilter.leavesOutEvery` and `OnAudioQueryDataSource.markExcluded`. Change both.
- "Clear downloaded info" also deletes the lyrics found online, with the timing the user set on them.

**Start-up and Android**

- Nothing awaited before `runApp` may need an activity: `audio_service` can run `main()` without one.
- The channels made in `MainActivity` are missing then. Their Dart side takes that as no answer (`PlatformOpenedFile`), or the channel becomes a plugin, as `packages/troona_widget` did.
- The home screen widget's words and Last.fm's bios follow the phone's language, not the one picked in Settings. The notification channel's name changes at the next start.

**Pages**

- Never open an album, an artist or a playlist by route name: each name belongs to one tab, and going by it switches tabs.
- From the shell, `GoRouterState.of(context)` never shows Now Playing, which is pushed on the root navigator: ask `AppShell.locationOf`. Neither shows an editor, which is not a route of `go_router`.
- A page pushed over a tab needs an opaque background (`_overTab` in the router), or the page below shows through as it slides.
- Under the bottom bar, a tab's root page pads with `context.bottomBarInset()`, a pushed page with `context.bottomBarInset(tabs: false)`.
- To take the glow off a page, pass `glow: false` to `DynamicBackground`. Swapping the widget would mount the page over it again.
- An `InkWell` with `onLongPress` sets `enableFeedback: false`, or the system's buzz doubles the haptic.
- A shortcut never changes the Library's filter or sort, except See all in Search. Home shows no artists and no playlists on purpose: two tabs already do.
- `labelTertiary` is for what can be missed: it falls to about 4:1 over a glow. Small text to be read takes `labelSecondary`, or `PaletteInk` below a `PaletteInkScope`, as the lyrics do: without one, it is the ink of the app's own glow.
- Grey covers glow red (the saturation floor in `CoverPalette`). It is known, and left for a change of its own.

## When you add

**A setting**

1. `AppSettings`: the field, its default, `copyWith`, `props`.
2. `SettingsRepositoryImpl`: a key in `_K` and in `_K.all` (Reset clears only what is listed there), its read, its write.
3. `SettingsCubit`: a setter, and a line in `restore` when the value belongs to the phone or turns a lookup on.
4. `BackupCodec`: write it, and read it leniently, with the default when it is missing. An older backup then puts that default over this phone's choice: to keep the choice, do as `Backup.appearanceSaved`.
5. A row on the page of its category, never on the root of Settings: an entry in `AppIcons`, a title, and a subtitle that says what it does. What cannot be undone goes last on Storage, with `destructive: true`.
6. `settings_repository_impl_test.dart` and `backup_codec_test.dart`.

**An Isar collection.** The model in the feature's `data/models/`, its schema in the `schemas` of its data source, handed over in `injection.dart`, then `build_runner`. A new collection or a new nullable field needs no migration. On the rows already stored, a new `int` that is not nullable reads -9223372036854775808, whatever its initial value in Dart.

**An online lookup, or anything more that one sends.** Say it in [docs/privacy-policy.md](docs/privacy-policy.md) and in the `privacy...` texts of both `.arb` files. They must agree.

**A version.** `version` in `pubspec.yaml`, its section in [CHANGELOG.md](CHANGELOG.md) (one short sentence per entry, for people who use the app), a `Release` at the top of `releaseNotes()` when What's new should open. The GitHub release starts from [.github/RELEASE_TEMPLATE.md](.github/RELEASE_TEMPLATE.md), which GitHub does not load by itself. Its APKs come from `flutter build apk --release --android-skip-build-dependency-validation --no-tree-shake-icons --split-per-abi`, with `android/key.properties` in place: without it the build only warns, and signs with the debug key.
