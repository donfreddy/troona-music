# Backlog

Known faults and ideas, in no promised order. The [roadmap](README.md#roadmap) holds what is planned for the people who use Troona. Take a line out with the change that settles it.

## Bugs

Found by reading the code in December 2026. "To see on a phone" means the code says so, but nobody has watched it happen yet.

### Playback

- **Music starts by itself after a call.** Paused before the call, it plays once the call ends: `AudioSessionService` resumes at the end of an interruption without remembering whether anything was playing. No test covers this class. To see on a phone.
- **Now Playing opens twice.** When the app starts with Now Playing closed, the first pause or song change after opening it pushes a second one, and closing takes two swipes. `AppShell` compares with the shell's own location, which is never `/player`. To see on a phone.
- **Repeat shows off while the song loops.** With repeat on and nothing in Up next, a song played alone (On repeat, Rediscover, Open with) resets the queue's repeat but not the player's (`JustAudioAdapter.playTrack`).
- **The speed shown goes back to normal with a new album**, while the music stays at the speed chosen (`PlayerBloc`, from loading to active). The saved session gets the wrong one.
- **Previous and Next do nothing on the widget** once the app's process is gone. Only Play brings the session back (`AudioHandlerImpl`).
- **"Lower volume for notifications", turned off, may do nothing** on Android 8 and later: the system lowers the volume by itself unless `androidWillPauseWhenDucked` is set. To see on a phone.
- On Android 7, an app that dies while a notification has the volume lowered comes back at 30 %, and stays there: the session saves the lowered volume (`PlayerBloc`), and nothing in the interface changes it.
- Previous does not do the same thing everywhere: in the app it first restarts a song past 3 seconds, from the lock screen, the widget or a headset it always goes to the song before.
- A file Android cannot open is analysed again each time it is about to play, every 10 minutes at most: `TrackEdgesChannel.kt` takes every `IOException` for a passing one.

### Library and Home

- After a failed rescan, a new filter or sort does not show: the error state always has the same rebuild key (`library_page.dart`).
- A cover changed inside a file is not read again until the covers cache is cleared (`ArtworkExtractor`).
- A song titled "Audio", or in a folder named "UI" or "System", is left out without a word (`OnAudioQueryDataSource`).
- An album's card and its page can show another cover, year or order of artists: `LibraryGrouping` takes them from the first song read, and the two read the songs in another order.
- Someone with songs and no plays never sees Home's welcome card: Recently played is filled with the newest songs, so the "fresh" state cannot happen (`HomeFeed.isColdStart`).
- "More by SZA" reads "More by Sza" (`toTitleCase`). "Unknown Album" stays in English in the French app.

### Online

- Lyrics the user removed are looked for again after 30 days, though the app says that only a new search brings them back (`LyricsRepositoryImpl`).
- A song with no artist is kept as "no lyrics" for 30 days without any source being asked, and correcting its artist does not undo it. Only a new search by hand does.
- An album cover from Deezer is the first result, unchecked: it can be another album's. It is asked for even when the album has its own cover.

### Backup and report

- **The problem report is nearly empty in a release.** `appLogger` drops everything there: the `logger` package's default filter prints in debug only, and `_buildLogger` sets no other. The log holds the errors nobody caught, and none of the warnings it was made for. Once fixed, the interceptor of `ApiClient` writes the address of each failed lookup, with names of artists, albums and songs and the Last.fm key: take them out first, or say so in the privacy policy.
- A backup over 20 MB is written, then refused when it is restored (`BackupCodec.maxBytes` is checked on reading only).

### Interface

- The error state of album, artist and playlist pages has no back button.
- Recently added, Recent albums and an artist's songs end 70 dp too low: `bottomBarInset()` without `tabs: false`.
- Now Playing draws three blurs on Full: the lens, the dock and its bottom bar.
- Grey covers glow red (the saturation floor in `CoverPalette`).
- Contrast: hints of the add to playlist sheet at 3.4:1, the drag handle of a playlist at 1.9:1.
- The Library's Shuffle vibrates twice, and some menus open with no tick at all.
- With the phone's animations off, the small equalizers of the rows and of the queue keep moving, and so do the loading placeholders: Flutter does not shorten an animation that repeats, and they do not read the setting.
- Now Playing's options button is 40 dp wide, and Home's welcome button has no role for screen readers.
- Under repeat all, a swipe on the mini player goes from the last song to the first, and the covers of Now Playing stop at the last.
- Liking a song from the row of a smart playlist does not show the heart, as the other lists do.
- The initials of an artist whose name starts with an emoji cut it in half (`ArtistAvatar`).
- On Balanced, a header going away turns opaque as soon as any page below it blurs, not only the one it goes back to (`GlassSliverHeader`).
- Your listening shows the top artist with the cover of a song, even when a photo of them was downloaded: it does not use `ArtistAvatar`.
- The privacy page in the app says less than [the policy](docs/privacy-policy.md): the phone's language sent to Last.fm, names sent ahead of time, lyrics looked up with the screen off, what the report and the backups hold.

### To clean up

- Never used: `TrendingRow`, `ShimmerRow`, `SettingsSectionHeader`, `SliderTile`, `GetHomeFeedUseCase`, `GetAlbumsUseCase`, `GetArtistsUseCase`, `SearchTracksUseCase`, `AlbumModel`, `ArtistModel`.
- `injectable` and `injectable_generator`: 17 annotations that generate nothing.
- `pubspec.yaml` asks for Dart 3.10.8, but the packages of `pubspec.lock` need Dart 3.13 and Flutter 3.44.
- The rule "a filter that would leave out every song is not applied" is written twice, in `ScanFilter` and in `OnAudioQueryDataSource`.
- French texts written in the code: a failure message in `PlaylistRepositoryImpl`, the stored name of the likes playlist.
- The README's two badges (`github-download.svg`, `openapk.svg`) ship inside the app, since `pubspec.yaml` bundles all of `assets/images/`.
- Doc comments that no longer match the code, to reread one by one in: `album_track_list_tile.dart`, `app_bottom_nav_bar.dart`, `app_colors.dart`, `app_database.dart`, `app_layout.dart`, `app_logger.dart`, `app_settings.dart`, `audio_service_initializer.dart`, `audio_service_port.dart`, `backup_labels.dart`, `blur_budget.dart`, `color_primitives.dart`, `cover_background.dart`, `full_player_page.dart`, `glass_filter.dart`, `glass_icon_button.dart`, `glass_sliver_header.dart`, `glass_theme.dart`, `haptics_helper.dart`, `home_hero_banner.dart`, `home_page.dart`, `injection.dart`, `isar_library_data_source.dart`, `isar_play_history_data_source.dart`, `just_audio_adapter.dart`, `local_audio_data_source.dart`, `lyrics.dart`, `media_like_sync.dart`, `now_playing_widget_port.dart`, `play_history_recorder.dart`, `play_shuffle_buttons.dart`, `player_utility_dock.dart`, `playlist_detail_page.dart`, `progress_ring.dart`, `queue_sheet.dart`, `recently_added_page.dart`, `run_auto_backup_use_case.dart`, `settings_cubit.dart`, `show_track_actions.dart`, `smart_playlist_editor_page.dart`, `stored_track_repository.dart`, `track_matcher.dart`, `track_row_artwork.dart`, `NowPlayingWidget.kt`.

## Ideas

### Library

- Load the songs page by page, and scan in an isolate, for libraries over 10,000 songs.
- A search that forgives typing mistakes.
- Watch the music folders and add new songs without a scan.
- Write the corrected tags into the files, for those who want it.
- Show the format and the bitrate of a song.

### Playback

- A sleep timer that stops at the end of the album. Today it stops after a time or at the end of the song.

### Beyond the app

- Android Auto, CarPlay, watches.
- Casting. An early build had a demo of it with no protocol behind, removed before 1.0: to discuss, not promised.
- Crash reports, if they can stay a choice of the user.
- Share a song as an image, as Your listening does.
- Integration tests of the main paths.

### Glass

Measure before and after each of these: `flutter run --profile`, the raster times of DevTools, 10 seconds each for the album grid scrolling under its collapsed header, an album page at rest while it plays, covers swiped in Now Playing, the queue opening, and a song change on a tab. The goal is 90 % of the frames within the screen's budget, on a recent phone, on one with 6 GB and a modest GPU, and on one under 3 GB.

- `BackdropGroup`: one capture shared by the blurs of a screen. To measure first.
- The blurred background baked into an image, with a fine grain against banding.
- A guard that lowers the glass when frames take too long. Today `GlassTier` only guesses from Android's version and the memory.
- Slower looping animations on Balanced and No blur (`MiniEqualizer`).
- A spectrum behind Now Playing.
