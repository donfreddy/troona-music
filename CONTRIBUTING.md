# Contributing to Troona

Thanks for considering a contribution. This document covers the local setup, the conventions the codebase follows, and what a pull request needs before it can be merged. Everyone participating is expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to contribute

- **Bug reports**: see [Reporting a bug](#reporting-a-bug) below.
- **Translations**: add or improve a locale, see [Translations](#translations).
- **Code**: fixes and well-scoped features. [`BACKLOG.md`](BACKLOG.md) lists known faults to pick from. For anything beyond a small fix, open an issue first describing the change, so the approach can be agreed on before you invest time in an implementation that might not fit the architecture.

Troona is a product with a strong design and architecture point of view (see [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)). A PR that works but breaks a layering rule or the glass performance budget will be asked to change before merge, not merged with a follow-up TODO.

## Development setup

```bash
git clone https://github.com/<your-username>/troona-music.git
cd troona-music
flutter pub get
flutter run
```

You need a device or an emulator with audio files on it: Troona has no demo library. On Android, debug builds install as Troona Dev, next to the release app and with their own data.

The generated files (`*.g.dart`, `app_localizations*.dart`) are committed. Run the generator again only after you change an Isar collection:

```bash
dart run build_runner build
```

## Project conventions

### Architecture

Read [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) before touching `lib/features/*`. The two rules that matter most for a review:

1. **The domain layer stays plain Dart.** It imports `dartz`, `equatable`, the `Failure` types of `lib/core/error/` and other domain code: no widget, no plugin, nothing from `data/` or `presentation/`. If your use case or entity needs one of those, it belongs in another layer. Three files break this rule today, and the architecture guide names them: they are not examples.
2. **The audio engine stays behind `AudioServicePort`.** Only the adapters (`data/adapters/` in `player` and `equalizer`) and `lib/services/audio/` import `just_audio`, `audio_service` or `audio_session`.

Do not change a module's public API (a repository interface, a use case signature, an exported entity) without discussing it in the related issue first: treat public interfaces as a contract other code already relies on.

### Commits

[Conventional Commits](https://www.conventionalcommits.org/), in English:

```
feat(library): edit a song's or an album's info
fix(backup): keep the phone's accent when a backup does not name one
refactor(player): run playback on two decks
docs: describe the home screen widget
chore(library): keep TrackModel.folder out of the Isar schema
```

Keep commits logically scoped: a refactor and a behavior change belong in separate commits even within the same PR.

### Style

- `dart format` and `flutter analyze` must be clean (the CI workflow in `.github/workflows/ci.yml` checks both, then runs `flutter test`).
- Follow the naming and structure already used in the feature you are touching over introducing a new convention. If the codebase does it one way in nine places and you want a tenth way, raise it in the PR description rather than silently diverging.
- No comments that restate what the code does. A comment earns its place only when it explains a non-obvious *why*: a workaround, an invariant, a constraint that isn't visible from the code itself.

### Tests

- Pure logic, blocs and repositories: `test/unit/`. Widgets: `test/widget/`.
- Reuse the shared doubles in `test/helpers/fake_player.dart` (`FakeAudioPort`, `buildTestPlayerBloc`, `testTrack`) instead of writing new ones for player-related tests.
- Isar tests run against the real engine, with the library `isar_plus_flutter_libs` ships for macOS and Linux (`hostIsarLibrary` in `test/helpers/isar_host.dart`); on another host they are skipped. Do not mock the database for new storage code.
- A non-trivial function (anything with branching, edge cases, or a failure mode) needs a test covering its edge cases, not just the happy path.

### Translations

Troona currently ships English and French (`lib/l10n/app_en.arb`, `lib/l10n/app_fr.arb`), generated via `flutter gen-l10n` (config in `l10n.yaml`) into `AppLocalizations`.

To add a string:

1. Add the key to `lib/l10n/app_en.arb` (the template file). A text with a placeholder or a plural also needs its `@key` entry, which types the placeholders; add a `description` there when the text alone does not say where it shows.
2. Add the same key to every other `.arb` file. No test compares the files, so check it yourself: a key missing from one of them shows in English there.
3. Run `flutter gen-l10n` and commit the `app_localizations*.dart` files it writes.
4. Use the text with `context.l10n.yourKey` (`lib/core/extensions/context_ext.dart`), never a string written in `presentation/`.

To add a language, create `lib/l10n/app_<code>.arb` with every key of `app_en.arb`, run `flutter gen-l10n`, then add the language to `AppLanguage` (`lib/features/settings/domain/entities/app_settings.dart`) and to its picker in Settings > Appearance. The home screen widget has its own texts, in `android/app/src/main/res/values-<code>/strings.xml`.

## Before opening a pull request

```bash
dart format --output=none --set-exit-if-changed lib test packages
flutter analyze
flutter test
```

All three must pass: this is exactly what CI runs. In the PR description, show the result (a pasted test summary or a screenshot), not just a claim that it passes. For a UI change, include a before/after screenshot or screen recording.

## Reporting a bug

Open an issue with:

- What you expected vs. what happened.
- Steps to reproduce (the exact tap sequence if it's a UI bug).
- Device, OS version and Troona version (Settings > About).
- The part of the local log that covers the bug, if there is one. The log holds the errors the app did not handle; Settings > About > Report a problem shares it, with the version and the device. File names can appear in it, so remove what you do not want to share.

## License

By contributing, you agree that your contribution is licensed under the project's [MIT License](LICENSE).
