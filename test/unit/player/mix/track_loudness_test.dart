import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_plus/isar_plus.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/data/adapters/platform_track_edge_analyzer.dart';
import 'package:troona/features/player/data/adapters/platform_track_loudness_analyzer.dart';
import 'package:troona/features/player/data/repositories/track_loudness_repository_impl.dart';
import 'package:troona/features/player/data/sources/isar_track_loudness_data_source.dart';
import 'package:troona/features/player/domain/entities/loudness_reading.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/ports/track_edge_analyzer.dart';
import 'package:troona/features/player/domain/ports/track_loudness_analyzer.dart';
import 'package:troona/features/player/domain/repositories/track_loudness_repository.dart';
import 'package:troona/services/mix/track_loudness_prefetcher.dart';

import '../../../helpers/fake_player.dart';
import '../../../helpers/isar_host.dart';

final class _Analyzer implements TrackLoudnessAnalyzer {
  final asked = <String>[];
  Object? error;

  /// 10 s at a constant -20 LUFS.
  @override
  Future<List<double>> powersOf(Track track) async {
    asked.add(track.id);
    if (error case final e?) throw e;
    return List.filled(100, 0.01 * 1.172);
  }
}

final class _Repository implements TrackLoudnessRepository {
  final asked = <String>[];

  @override
  Future<LoudnessReading?> loudnessOf(Track track) async {
    asked.add(track.id);
    return const LoudnessReading(-10);
  }

  @override
  LoudnessReading? storedOf(Track track) => null;
}

Track _albumTrack(String id, int number, {int album = 7}) =>
    testTrack(id, durationMs: 180000)
      ..albumId = album
      ..trackNumber = number;

void main() {
  group('TrackLoudnessRepositoryImpl', () {
    late Directory dir;
    late Isar isar;
    late _Analyzer analyzer;
    late TrackLoudnessRepositoryImpl repo;
    late Track track;

    final library = hostIsarLibrary();
    final skip = library == null
        ? 'No Isar core for ${Platform.operatingSystem}'
        : null;

    setUpAll(() async {
      if (library != null) await Isar.initialize(library);
    });

    setUp(() async {
      track = testTrack('a', durationMs: 200000)
        ..size = 1000
        ..dateModified = DateTime(2026, 11, 1);
      if (skip != null) return;
      dir = await Directory.systemTemp.createTemp('track_loudness_test');
      isar = Isar.open(
        schemas: IsarTrackLoudnessDataSource.schemas,
        directory: dir.path,
        inspector: false,
      );
      analyzer = _Analyzer();
      repo = TrackLoudnessRepositoryImpl(
        store: IsarTrackLoudnessDataSource(isar),
        analyzer: analyzer,
      );
    });

    tearDown(() async {
      if (skip != null) return;
      isar.close(deleteFromDisk: true);
      await dir.delete(recursive: true);
    });

    test('measures once, then reads it back, at once too', () async {
      expect(repo.storedOf(track), isNull);
      expect((await repo.loudnessOf(track))!.lufs, closeTo(-20, 0.01));
      expect(repo.storedOf(track)!.lufs, closeTo(-20, 0.01));
      track.size = 2000;
      expect(repo.storedOf(track), isNull, reason: 'another file');
      track.size = 1000;
      expect((await repo.loudnessOf(track))!.lufs, closeTo(-20, 0.01));
      expect(analyzer.asked, ['a']);
    }, skip: skip);

    test('another file under the same id is measured again', () async {
      await repo.loudnessOf(track);
      track.size = 2000;
      await repo.loudnessOf(track);
      track.dateModified = DateTime(2026, 11, 2);
      await repo.loudnessOf(track);
      expect(analyzer.asked, ['a', 'a', 'a']);
    }, skip: skip);

    test('a file that cannot be read is remembered with no level', () async {
      analyzer.error = const UnreadableTrack('MediaCodec');
      expect((await repo.loudnessOf(track))!.lufs, isNull);
      expect((await repo.loudnessOf(track))!.lufs, isNull);
      expect(analyzer.asked, ['a']);
    }, skip: skip);

    test('a passing failure stores nothing: tried again next time', () async {
      analyzer.error = TimeoutException('decoder');
      expect(await repo.loudnessOf(track), isNull);
      analyzer.error = null;
      expect((await repo.loudnessOf(track))!.lufs, closeTo(-20, 0.01));
      expect(analyzer.asked, ['a', 'a']);
    }, skip: skip);
  });

  group('PlatformTrackLoudnessAnalyzer', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final track = testTrack('a', durationMs: 200000);
    tearDown(
      () => messenger.setMockMethodCallHandler(
        PlatformTrackEdgeAnalyzer.channel,
        null,
      ),
    );

    test('asks the shared channel and reads the powers', () async {
      MethodCall? asked;
      messenger.setMockMethodCallHandler(PlatformTrackEdgeAnalyzer.channel, (
        call,
      ) async {
        asked = call;
        return {
          'durationMs': 200000,
          'segmentMs': 100,
          'powers': [0.5, 1, 0.25],
        };
      });
      expect(await PlatformTrackLoudnessAnalyzer().powersOf(track), [
        0.5,
        1.0,
        0.25,
      ]);
      expect(asked!.method, 'loudness');
      expect(asked!.arguments, {'uri': 'content://a', 'path': '/music/a.mp3'});
    });

    test('a file it cannot read is unreadable; anything else is '
        'passing', () async {
      messenger.setMockMethodCallHandler(
        PlatformTrackEdgeAnalyzer.channel,
        (call) async => throw PlatformException(code: 'unreadable'),
      );
      await expectLater(
        PlatformTrackLoudnessAnalyzer().powersOf(track),
        throwsA(isA<UnreadableTrack>()),
      );

      messenger.setMockMethodCallHandler(
        PlatformTrackEdgeAnalyzer.channel,
        (call) async => throw PlatformException(code: 'failed'),
      );
      await expectLater(
        PlatformTrackLoudnessAnalyzer().powersOf(track),
        throwsA(isA<PlatformException>()),
      );
    });

    test('powers at another segment length, or none, are unreadable', () {
      for (final map in [
        {
          'segmentMs': 50,
          'powers': <double>[1],
        },
        {'segmentMs': 100},
        {
          'segmentMs': '100',
          'powers': <double>[1],
        },
      ]) {
        expect(
          () => PlatformTrackLoudnessAnalyzer.powersFrom(map),
          throwsA(isA<UnreadableTrack>()),
          reason: '$map',
        );
      }
    });
  });

  group('TrackLoudnessPrefetcher', () {
    test('targets the song playing, the next, then the rest of its '
        'album run', () {
      final tracks = [
        _albumTrack('a1', 1),
        _albumTrack('a2', 2),
        _albumTrack('a3', 3),
        _albumTrack('a4', 4),
        _albumTrack('x', 1, album: 9),
        _albumTrack('a5', 5),
      ];
      final queue = Queue.fromTracks(tracks, startIndex: 1);
      expect(
        TrackLoudnessPrefetcher.targetsOf(queue).map((t) => t.id).toSet(),
        {'a2', 'a3', 'a4'},
      );
    });

    test('a song apart from any run targets only itself and the next', () {
      final tracks = [
        _albumTrack('a', 1),
        _albumTrack('b', 1, album: 8),
        _albumTrack('c', 1, album: 9),
      ];
      expect(
        TrackLoudnessPrefetcher.targetsOf(
          Queue.fromTracks(tracks),
        ).map((t) => t.id),
        ['a', 'b'],
      );
    });

    test('a long album is read ahead up to runLimit songs', () {
      final tracks = [
        for (var i = 1; i <= TrackLoudnessPrefetcher.runLimit + 10; i++)
          _albumTrack('t$i', i),
      ];
      final ids = TrackLoudnessPrefetcher.targetsOf(
        Queue.fromTracks(tracks),
      ).map((t) => t.id).toSet();
      expect(ids.length, TrackLoudnessPrefetcher.runLimit + 1);
      expect(ids, isNot(contains('t${TrackLoudnessPrefetcher.runLimit + 2}')));
    });

    test('measures the run one song at a time, each once', () async {
      final port = FakeAudioPort();
      final repository = _Repository();
      final prefetcher = TrackLoudnessPrefetcher(
        port: port,
        repository: repository,
        wanted: () => true,
      )..start();
      addTearDown(prefetcher.stop);
      final tracks = [for (var i = 1; i <= 3; i++) _albumTrack('t$i', i)];

      port.queueCtrl.add(Queue.fromTracks(tracks));
      await pumpEventQueue();
      expect(repository.asked, ['t1', 't2', 't3']);
      expect(prefetcher.loudnessOf(tracks[2])!.lufs, -10);

      port.queueCtrl.add(Queue.fromTracks(tracks, startIndex: 1));
      await pumpEventQueue();
      expect(repository.asked, ['t1', 't2', 't3']);
    });

    test('measures nothing while levelling is off', () async {
      final port = FakeAudioPort();
      final repository = _Repository();
      final prefetcher = TrackLoudnessPrefetcher(
        port: port,
        repository: repository,
        wanted: () => false,
      )..start();
      addTearDown(prefetcher.stop);

      port.queueCtrl.add(Queue.fromTracks([_albumTrack('a', 1)]));
      await pumpEventQueue();
      expect(repository.asked, isEmpty);
    });
  });
}
