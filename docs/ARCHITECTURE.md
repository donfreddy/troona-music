# Architecture

How Troona is built, and why. This guide says where things are, the rules that hold everywhere, and the reasons the code does not show. The details are in the doc comments of the classes named here: read those next.

The [README](../README.md) presents the app. [CONTRIBUTING](../CONTRIBUTING.md) covers the setup and the conventions. The rules for the interface (one entry point per kind of surface, the blur budget) are in [CLAUDE.md](../CLAUDE.md).

- [Layers](#layers)
- [Start-up and dependencies](#start-up-and-dependencies)
- [State](#state)
- [Navigation](#navigation)
- [Player](#player)
- [Queue](#queue)
- [Library](#library)
- [Playlists](#playlists)
- [Lyrics](#lyrics)
- [Listening history](#listening-history)
- [Storage](#storage)
- [Backups](#backups)
- [Online lookups](#online-lookups)
- [Design system](#design-system)
- [Android integration](#android-integration)
- [Tests](#tests)

## Layers

```text
lib/
├── main.dart               # Entry point: error log, dependencies, MaterialApp
├── app_shell.dart          # The tabs' shell: bottom bar, toasts, what runs with the app
├── boot_failure_app.dart   # Shown when the dependencies cannot start
├── core/                   # database, di, error, extensions, layout, network, router, theme, utils
├── features/               # backup, equalizer, history, home, library, lyrics, metadata, permissions,
│                           # player, playlist, search, settings, updates, whats_new
├── services/               # audio, history, metadata, mix, scanner, widget
├── shared/widgets/         # Widgets used by several features
└── l10n/                   # The texts (.arb) and the classes generated from them
```

A feature has up to three layers:

- `domain/`: entities, interfaces (repositories, ports), use cases and pure services. Plain Dart: `dartz`, `equatable`, the `Failure` types of `core/error/` and other domain code, never a widget, a plugin, `data/` or `presentation/`. `queue.dart` is the one file that imports Flutter, for `@immutable` and `listEquals`.
- `data/`: Isar models, data sources, adapters and the implementations of the interfaces.
- `presentation/`: pages, widgets, blocs and cubits, on top of the domain.

No test enforces these rules, and a few places break them. Do not take them as examples:

- `library_repository.dart` and `scan_library_use_case.dart` (domain) import `ScanProgress` from the scanner in `lib/services/`.
- The player and the shell read `PlaybackSessionStore`, a class of `data/`, directly.
- The `data/` layers of backup, home, playlist, search and settings read other features' data sources, mostly the library's.
- A few files of `core/` and `shared/` import a feature: the injection and the router by nature, the theme for the settings it draws.

`lib/services/` holds what belongs to no page and must run without one: the scan, the play history recorder, the audio start-up, the analysis of the songs about to play, the home screen widget's feed.

## Start-up and dependencies

`main()` opens the error log, asks for portrait and edge to edge, runs `configureDependencies()`, then `runApp`. A failure there shows `BootFailureApp`.

One constraint shapes this order. `audio_service` can run `main()` with no activity: a headset button, the system media controls or the home screen widget start the app without its interface. A platform channel that needs an activity then never answers, so nothing before `runApp` may await one. Orientation and system bars are asked for without waiting, and the manifest locks portrait on Android.

`lib/core/di/injection.dart` registers everything by hand in `get_it`, in dependency order. The `injectable` annotations left on a few classes generate nothing.

- Eager singletons: what must work with no page open or from the first frame. The audio port, the equalizer, `PlayerBloc`, `PlayHistoryRecorder`, `MediaLikeSync`, `NowPlayingWidgetSync`, the two analysis prefetchers, `SettingsCubit` (loaded before the first frame, so none shows another accent, glass or language).
- Lazy singletons: use cases, most repositories, and the cubits several pages share (`MaintenanceCubit`, `BackupCubit`, `UpdateCubit`).
- Factories: the bloc or cubit of one page (`HomeBloc`, `SearchBloc`, the detail blocs) and `LibraryBloc`, made once by the shell.

Several objects receive a function instead of a setting: the audio adapter, the scanner and the recorder read the settings when they need them, so a change applies without a restart.

## State

`flutter_bloc` throughout. `main.dart` provides six singletons above the router (player, palette, likes, sleep timer, equalizer, selection), the shell provides `LibraryBloc`, and each page creates its own. The cubits of Settings (`SettingsCubit`, `MaintenanceCubit`, `BackupCubit`, `UpdateCubit`) are provided on its pages, and the first one on Now Playing too: elsewhere, read them from `getIt`. A singleton is provided with `BlocProvider.value`, which never closes it.

The playback position is not a state: `PlayerBloc.progress` is a listenable for painters and `ValueListenableBuilder`s. A `BlocBuilder` on the position would rebuild its subtree several times a second.

## Navigation

`go_router`, in `lib/core/router/app_router.dart`.

- A `StatefulShellRoute` holds the four tabs, `/home`, `/library`, `/search` and `/playlists`, each with its own navigator. Hidden tabs stay mounted (`tabsContainer`) with their heroes off: two tabs can show the same cover, and a flight into Now Playing would meet it twice.
- Now Playing (`/player`) and the permission page (`/permission`) are outside the tabs. Until audio access is granted, a redirect sends every route to the permission page.
- Album and artist pages are declared in all four tabs, so they open in the tab shown. Open them with `context.pushAlbum` and `context.pushArtist`, or with `pushDetailInTab` from a sheet or Now Playing, where no page context names the tab. Their route names belong to the Library's tab: going by name switches tabs.
- The tab pages are transparent over the shell's background. A page pushed over them must be opaque, or the page below shows through while it slides: `_overTab` wraps the routes whose page paints none.
- The editors (playlist, smart playlist, song info) are pushed on the root navigator, above the bottom bar.

Now Playing opens by a morph from the mini player (`NowPlayingHero`). The route fades nothing: the page fades its own layers while the heroes fly.

## Player

```text
pages ──> PlayerBloc ──> use cases ──> PlayerRepository ──> AudioServicePort
                                                                  ▲
media controls, headset ──> audio_service ──> AudioHandlerImpl ───┤
                                                                  │ implements
                                                           JustAudioAdapter ──> just_audio
```

`AudioServicePort` is the only thing the app knows of the audio engine, and `JustAudioAdapter` implements it. `AudioHandlerImpl` passes the system's media controls on to it. It adds three things: Play with nothing loaded first brings back the saved session (a headset button, the widget), Android can offer the last song in its media controls once the app is closed, and the heart of the notification goes to `MediaLikeButton`.

**Two decks.** The adapter plays on two players, so that a song can start under the end of another. The active deck holds the queue, takes every command and feeds the port's streams. The other one loads the queue shortly before a transition is due, starts silent under the end of the song, and becomes the active deck at once: the screen and every command move to the song coming while the deck left behind only fades out. Without a transition, the active deck moves on by itself, gapless.

**Transitions** (`TransitionPlanner`). A plan says where in the song playing the next one comes in, and where the first one ends. There is none under repeat one, after the last song of a queue that does not repeat, when the songs would overlap for less than a second, or between two songs that follow on an album kept whole. The last case is judged by track numbers only: MediaStore makes one album of a folder of untagged singles, which would otherwise never fade. With smart transitions (Android), the plan starts from where the music really starts and ends (`EdgeDetector`). It is fixed when the next song is prepared; edges found too late give way to the plain plan.

**Even out volume** (Android, `VolumeLeveler`). Each song plays at a factor that brings it to one loudness. The factor is at most 1, since the player cannot boost: quiet songs stay as they are. A song never changes factor while it plays; a measure found late serves the next time. Songs that follow on an album share one factor, so the album keeps its own dynamics.

Both analyses decode the files on the native side (`TrackEdgesChannel.kt`, `TrackLoudness.kt`), one song at a time and only for the songs about to play (`QueueAnalysisPrefetcher`). Their results are stored with the file's size and date, so a changed file is analysed again.

**Equalizer** (Android, `EqualizerPort`, `JustAudioEqualizer`). In just_audio an effect belongs to one player, so each deck has its own set, and what changes goes to both. The curve is kept in hertz (`EqCurve`) and sampled at the bands of the phone, so a preset or a profile fits any phone. Some phones cannot load a song with audio effects: `EqualizerProbe` watches the first load of each launch, and after two launches in a row that died there it turns the equalizer off for good.

Fades, levelling and the equalizer's anti-clip trim are all factors on the player's volume. None of them shows in the port's volume stream or in the saved session.

## Queue

`Queue` holds two layers in one list:

- the context: the album, playlist or songs the queue was started from, in order or shuffled;
- Up next: the songs queued by hand, which play right after the current one, before the rest of the context.

The engine plays one flat list, so the port and the adapter only speak of indexes in it. Shuffle and repeat apply to the context. A song queued by hand leaves the queue once it has played. A new context keeps Up next right after its first song.

Rules that follow:

- Queue songs through `queueSong` and `queueSongs`. They toast once the player has confirmed, and play instead when nothing is loaded.
- Edits (`QueueEditEvent`) go through one sequential handler, so they apply in order. An edit stays within its layer.
- A jump or Previous that would leave Up next behind loads a rearranged queue (`Queue.playingAt`) instead of seeking.
- Once the mini player is dismissed, the engine still holds its queue. It is a dead one: never edit it.

`PlaybackSessionStore` saves the queue, the position and where the queue came from in the preferences. A song the library no longer shows leaves the restored queue; if it was the one playing, the session goes.

## Library

`MediaScannerService` scans in four phases: query the device, compare with the database, extract the covers, done. Rescans are silent, except for a toast when songs came or went, or when the scan failed.

- **What a scan keeps.** Fixed rules leave out ringtones, voice notes and unknown file types; then comes the user's filter (`ScanFilter`: shortest song, folders). A song left out by the user keeps its row, marked `excluded`: every library read skips it, but a backup and a restore still find it, and letting it back in brings back its likes, plays and playlists.
- **Artists and albums** are rebuilt from the whole library on each scan (`TrackModel.link`), not taken from MediaStore, which gives every distinct artist tag its own artist and splits an album saved in several folders. `ArtistCredits` reads the artists a tag names, `AlbumMerge` joins the albums. Ids Troona makes are negative, MediaStore's are positive.
- **Corrections** (`TrackEdit`) are kept in Troona and never written to the file. A scan lays them over the tags before it links artists and albums, so the library regroups as if the tags had been right.
- **Covers** are extracted once per song into the cache folder. Android may empty it: the scan notices and extracts them again.

MediaStore does not say what is a single: an album of at most three songs, named after one of them, is taken for one (`SingleRelease`). EPs are not told apart, on purpose: four songs may be half of a downloaded album.

Every screen builds albums and artists through `LibraryGrouping`, so the counts agree everywhere. A missing artist is stored as an empty string and shown through `context.artistName`.

## Playlists

A playlist keeps every song it was given, even one the library does not show (left out by the filter, or whose file is gone), so that it comes back in its place. Its page counts and moves only the songs shown, and `PlaylistOrder` maps those places onto the stored list. Likes are a playlist with a fixed id.

A smart playlist stores rules (`SmartRules`), never songs. `SmartPlaylist` works its songs out each time the page opens, from the library, every song's plays and the likes. All three are needed: a history read as empty would let every song into "never played". Rules are stored as JSON and read leniently, on the side of fewer songs: rules that cannot be read keep nothing.

On the first run of a month, `CreateMonthlyReplayUseCase` saves last month's most played songs as a normal playlist.

## Lyrics

Lyrics imported by the user come first, then those found online (`LyricsRepositoryImpl`). The text is stored as it was found and parsed on each read (`LrcParser`), so a better parser also serves what is already stored. Synced lyrics found online are kept for good. Plain ones, and the songs without any, are looked for again after 30 days, or after one when a source could not be reached. The timing the user sets is stored with them. Lyrics inside a file's own tags are not read yet.

## Listening history

`PlayHistoryRecorder` listens to the audio port, not to a page, so plays from the lock screen count too. `PlayCounter` decides what counts as a play: 30 s of listening, or half of a song shorter than a minute. Seeks never count.

Only the last plays are kept as events. Each play also feeds totals that are never pruned, per day, per song and per hour, written in the same transaction. Your listening, smart playlists, the artists' most played songs and Replay read the totals.

Days are the phone's own calendar days (`ListeningDay`). In When you listen, a night belongs to the evening before.

## Storage

One Isar database (`isar_plus`), opened by `AppDatabase`. Each data source declares its own collections and `injection.dart` hands them over, so `AppDatabase` knows no feature. A new collection or a new nullable field needs no migration.

| What                                   | Where                                                     | In a backup                    |
|----------------------------------------|-----------------------------------------------------------|--------------------------------|
| Songs of the library                   | Isar, `TrackModel`                                        | No, only described             |
| Playlists, likes, smart rules          | Isar, `PlaylistModel`                                     | Yes                            |
| Song corrections                       | Isar, `TrackEditModel`                                    | The texts, not the cover       |
| Covers picked by hand                  | Files, `troona_covers` in the app's support folder        | No                             |
| Plays and listening totals             | Isar, `PlayEventModel` and `listening_models.dart`        | Yes                            |
| Lyrics                                 | Isar, `TrackLyricsModel`                                  | Imported ones, and every timing |
| Edges and loudness of songs            | Isar, `TrackEdgesModel`, `TrackLoudnessModel`             | No, measured again             |
| Settings                               | Preferences, `SettingsRepositoryImpl`                     | Yes, except what is the phone's |
| Equalizer                              | Preferences, `PrefsEqualizerRepository`                   | Settings and profiles          |
| Queue and position                     | Preferences, `PlaybackSessionStore`                       | No                             |
| Covers read from the files             | Cache, `troona_artwork_cache`                             | No                             |
| Bios and photos found online           | Cache, `troona_metadata_cache`                            | No                             |

## Backups

A backup is a JSON file (`BackupCodec`) of the parts the user picks. Song ids differ from one phone to another, so a song is described by its tags, length, file name and size, and `TrackMatcher` finds it again, from the surest match to the loosest. A restore merges: restoring twice changes nothing.

- An imported file is untrusted input. A malformed song, playlist, play or total rejects the whole file; a record of the history that is only out of range is dropped. What came later (smart rules, most settings, equalizer, lyrics, song corrections) is optional and read leniently.
- A backup that holds the first four parts keeps format version 1, which older apps read. One that leaves any of them out is version 2, which they refuse, rather than restore it as if that part were empty.
- A restore leaves what belongs to the phone: the glass quality, the language, the history pause, and every online switch. It never turns a lookup on (`SettingsCubit.restore`).
- Backups go to a folder the user picks (the Storage Access Framework, `BackupFolderChannel.kt`), which needs no storage permission and survives an uninstall.
- The automatic backup runs when the app opens or comes back, never in the background, and removes only the automatic files of its own build. Builds that are not releases tag theirs, so the dev and release apps can share a folder.

## Online lookups

Off by default, each behind its own switch, and each source is contacted only while its switch is on. One exception: Check for updates now asks GitHub when the user taps it, switch on or off.

| Switch       | Source                            | Asked when                                              |
|--------------|-----------------------------------|---------------------------------------------------------|
| Bios         | Last.fm                           | An artist or album page opens                           |
| Photos       | Deezer                            | The same, and ahead of time for the library's artists   |
| Lyrics       | LRCLIB, then lyrics.ovh           | The lyrics of a song show, and none or old ones are kept |
| Update check | GitHub releases                   | Once a day; never downloads anything                    |

Ahead of time means the first 40 artists each time the library loads. When bios are on too, their names also go to Last.fm.

An artist's photo is taken from Deezer only when the search finds one of their own songs under that name (`DeezerArtistMatch`): a name alone finds namesakes. An image that comes with a Last.fm bio is used first, and an album cover from Deezer is the first result: neither has that check.

What each lookup sends is a promise made to the user. A change there also changes [privacy-policy.md](privacy-policy.md) and the privacy text of the app (`privacy...` keys of the `.arb` files, shown by `PrivacyPage`).

## Design system

Dark only, portrait only. The interface is drawn from three levels of tokens in `lib/core/theme/`:

1. primitives: raw colours (`ColorPrimitives`);
2. semantic: `AppColors`, `AppSpacing` (radii and bar heights too), `AppTypography`, `AppIcons`, `PaletteInk`;
3. components: one `GlassConfig` per surface and per quality, given by `GlassTheme`.

The visual direction started from a concept by Shimon Bar Yacov (AmazingUI); see the README's [design credit](../README.md#design-credit).

**Glass.** Three qualities, Full, Balanced and No blur, picked for the phone (`GlassTier`) or by the user, and carried by the theme (`GlassSettings`): changing the setting redraws every surface. A lower quality blurs fewer surfaces, never with a smaller sigma: Impeller blurs a large sigma on a smaller image, so the cost is in capturing what is behind, per filter and per pixel. Blur is for what floats (bars, headers, sheets, Now Playing), never for cards in scrolling content. The blur budget is in [CLAUDE.md](../CLAUDE.md).

**Colours of the place.** The tabs, Now Playing and playlist pages glow in the colours of the song playing (`TrackPaletteCubit`), album and artist pages in those of their own cover (`CoverBackground`). Both read them through `CoverPalette`, so a cover gives the same colours everywhere. It lifts every saturation to at least 0.4: a grey cover therefore glows red, a known fault.

**Text.** Text follows the phone's font size and wraps or stacks. Only parts of a fixed height cap it, at `AppLayout.maxTextScale`: the bars, Now Playing, segmented controls and a few others. The lyrics and their seek bar take their colours from `PaletteInk`, which keeps a contrast floor over the brightest point of the glow; other small text takes `labelSecondary`. `labelTertiary` is for what can be missed: it falls to about 4:1 over a glow.

**Shapes.** Round means an artist, the covers of Now Playing, or the record that turns on an album page. Everywhere else, the mini player included, a cover is a rounded square.

**Headers.** `GlassSliverHeader` is the header of every page that scrolls: a large title for the tabs and the lists, a hero for an album, an artist or a playlist. Only the three full-screen forms (playlist, smart playlist, song info) have a plain `AppBar`, and the permission page has no header. The header collapses into a glass bar. Content runs edge to edge under it, under the status bar and under the bottom bar.

**Reduced motion.** When the phone asks for no animations, Flutter shortens each one to 5 % of its length, except those that repeat. The large movements (heroes, carousel, lyrics, dialogs, marquees) also read the setting: they drop the movement and keep the fade.

## Android integration

The iOS target exists but has never been released. The equalizer, smart transitions, volume levelling, the widget, Open with and the backup folder are Android's.

- **Open with.** Another app hands Troona an audio file (`OpenedFileChannel.kt`, `OpenedFileHandler`). The song is found in the library by its MediaStore id, its path, or its name and size, never by a name alone. A file the library does not hold only shows a toast. `MainActivity` is `singleTask`: a second activity would take the one engine `audio_service` keeps and freeze the first. To play files from outside the library one day, two rules: keep them out of the history, likes, playlists and saved session, and check a `file:` path first. The activity is exported, so any app can send one, even a path inside Troona's own data.
- **Home screen widget** (`NowPlayingWidget.kt`). Its buttons are media keys: `audio_service` starts the app's Dart when it is not running, and Play brings back the saved session. What plays is sent through a small plugin of the project, `packages/troona_widget`, and not through a channel of the activity: `audio_service` can run the Dart with no activity, and only plugins are registered on that engine. The `home_widget` package would do it too, but brings Glance and WorkManager for two calls.
- **Scanning plugin.** `third_party/on_audio_query_plus_android` is a patched copy that asks for audio files only ([why](../third_party/on_audio_query_plus_android/TROONA_PATCH.md)).
- **Builds.** Debug and profile builds are `com.donfreddy.troona.dev`, "Troona Dev", beside the release app and with their own data. To work on real data, back up from the release app and restore in the dev one. On iOS every build has the release id, so a debug build replaces the app. A release build needs `android/key.properties`; without it, it is signed with the debug key.

## Tests

```text
test/
├── helpers/     # FakeAudioPort, buildTestPlayerBloc, testTrack (fake_player.dart), and other doubles
├── fixtures/    # The songs' schema as v1.8.0 stored it, to prove an old library still opens
├── fonts/       # Roboto, for layout tests that measure text
├── unit/        # Services, blocs, repositories, codecs, by feature
└── widget/      # Pages and widgets, by feature
```

- Isar tests run on the real engine, loaded by `hostIsarLibrary`, and are skipped on a host with no library for it. The database is not mocked: a single test still fakes a data source (`home_recently_played_test.dart`).
- `test/unit/architecture/icon_sources_test.dart` keeps icons in `AppIcons`.
- Layouts are checked at 360 x 640 dp, with the font at 1.3 and 2.0, and on tall phones. Tests that measure labels load Roboto (`loadRoboto`): the default test font has other widths.
