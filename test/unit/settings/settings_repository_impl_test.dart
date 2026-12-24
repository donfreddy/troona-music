import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:troona/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:troona/features/settings/domain/entities/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SettingsRepositoryImpl> repoWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SettingsRepositoryImpl(await SharedPreferences.getInstance());
  }

  test('defaults: online extras and update check off, glass auto', () async {
    final repo = await repoWith({});
    final settings = (await repo.loadSettings()).getOrElse(
      () => throw 'no settings',
    );
    expect(settings, const AppSettings());
    expect(settings.fetchOnlineMetadata, isFalse);
    expect(settings.fetchArtistArtwork, isFalse);
    expect(settings.fetchLyrics, isFalse);
    expect(settings.checkForUpdates, isFalse);
    expect(settings.glassQuality, GlassQuality.auto);
  });

  test('ignores the online extras keys of older builds', () async {
    final repo = await repoWith({
      'fetch_online_metadata': true,
      'fetch_artist_artwork': true,
    });
    final settings = (await repo.loadSettings()).getOrElse(
      () => throw 'no settings',
    );
    expect(settings.onlineExtrasEnabled, isFalse);
  });

  test('unknown enum name and wrong types fall back to defaults', () async {
    final repo = await repoWith({
      'glass_quality': 'superUltraGlass',
      'haptic_feedback_enabled': 'yes',
      'app_language': 'klingon',
    });
    final settings = (await repo.loadSettings()).getOrElse(
      () => throw 'no settings',
    );
    expect(settings.glassQuality, GlassQuality.auto);
    expect(settings.hapticFeedbackEnabled, isTrue);
    expect(settings.language, AppLanguage.system);
  });

  test('migrates a legacy integer enum index', () async {
    final repo = await repoWith({'glass_quality': 1});
    final settings = (await repo.loadSettings()).getOrElse(
      () => throw 'no settings',
    );
    expect(settings.glassQuality, GlassQuality.high);
  });

  test('saves and loads every field', () async {
    final repo = await repoWith({});
    const target = AppSettings(
      stopOnCallEnabled: false,
      resumeAfterCallEnabled: false,
      duckAudioOnNotification: false,
      keepShuffle: false,
      lyricsKeepScreenOn: false,
      crossfade: true,
      crossfadeSeconds: 9,
      keepAlbumsWhole: false,
      smartTransitions: false,
      levelVolume: true,
      fetchOnlineMetadata: true,
      fetchArtistArtwork: true,
      fetchLyrics: true,
      onlineExtrasOffered: true,
      checkForUpdates: true,
      historyPaused: true,
      hapticFeedbackEnabled: false,
      glassQuality: GlassQuality.off,
      accent: AppAccent.orange,
      blackBackground: true,
      language: AppLanguage.fr,
    );
    expect((await repo.saveSettings(target)).isRight(), isTrue);
    expect((await repo.loadSettings()).getOrElse(() => throw 'none'), target);
  });

  test('an unknown accent reads as lilac, a broken switch as off', () async {
    final repo = await repoWith({'accent': 'magenta', 'black_background': 1});
    final settings = (await repo.loadSettings()).getOrElse(() => throw 'none');
    expect(settings.accent, AppAccent.lilac);
    expect(settings.blackBackground, isFalse);
  });

  test('a crossfade length not offered reads as the default', () async {
    final repo = await repoWith({'crossfade_seconds': 7});
    final settings = (await repo.loadSettings()).getOrElse(() => throw 'none');
    expect(settings.crossfadeSeconds, const AppSettings().crossfadeSeconds);
  });

  test('a reset resumes a paused history', () async {
    final repo = await repoWith({});
    await repo.saveSettings(const AppSettings(historyPaused: true));
    await repo.resetSettings();
    final settings = (await repo.loadSettings()).getOrElse(() => throw 'none');
    expect(settings.historyPaused, isFalse);
  });

  test('reset keeps preferences that are not settings', () async {
    final repo = await repoWith({
      'glass_quality': 'off',
      'playback_session_v1': '{"session":1}',
    });
    await repo.resetSettings();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('playback_session_v1'), '{"session":1}');
    expect(prefs.get('glass_quality'), isNull);
  });

  test(
    'library filters are saved, a length not offered reads as the default',
    () async {
      final repo = await repoWith({});
      await repo.saveSettings(
        const AppSettings(minTrackSeconds: 60, excludedFolders: ['/a', '/b']),
      );
      final saved = (await repo.loadSettings()).getOrElse(() => throw 'no');
      expect(saved.minTrackSeconds, 60);
      expect(saved.excludedFolders, ['/a', '/b']);

      final odd = await repoWith({
        'min_track_seconds': 45,
        'excluded_folders': 3,
      });
      final read = (await odd.loadSettings()).getOrElse(() => throw 'no');
      expect(read.minTrackSeconds, 10);
      expect(read.excludedFolders, isEmpty);

      await odd.saveSettings(const AppSettings(excludedFolders: ['/a']));
      await odd.resetSettings();
      final reset = (await odd.loadSettings()).getOrElse(() => throw 'no');
      expect(reset.excludedFolders, isEmpty);
    },
  );
}
