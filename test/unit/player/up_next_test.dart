import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:troona/core/error/failures.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/library/domain/repositories/library_repository.dart';
import 'package:troona/features/player/data/playback_session_store.dart';
import 'package:troona/features/player/domain/entities/playback_state.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/entities/repeat_mode.dart';
import 'package:troona/features/player/presentation/bloc/player/player_bloc.dart';

import '../../helpers/fake_player.dart';

class _Library extends Fake implements LibraryRepository {
  final List<Track> tracks;
  _Library(this.tracks);

  @override
  Future<Either<Failure, List<Track>>> getTracksByIds(List<String> ids) async =>
      right(tracks);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final a = testTrack('a', durationMs: 200000);
  final b = testTrack('b', durationMs: 200000);
  final c = testTrack('c', durationMs: 200000);
  final d = testTrack('d', durationMs: 200000);
  final e = testTrack('e', durationMs: 200000);
  final x = testTrack('x', durationMs: 200000);
  final y = testTrack('y', durationMs: 200000);
  final album = [a, b, c];
  final otherAlbum = [d, e];

  late FakeAudioPort port;
  late PlaybackSessionStore store;
  late PlayerBloc bloc;
  late List<PlayerNotice> notices;

  Future<void> build({LibraryRepository? library}) async {
    bloc = buildTestPlayerBloc(port, store, library: library);
    notices = [];
    final sub = bloc.notices
        .where((notice) => notice is! TrackQueued)
        .listen(notices.add);
    addTearDown(() async {
      await sub.cancel();
      await bloc.close();
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = PlaybackSessionStore(await SharedPreferences.getInstance());
    port = FakeAudioPort();
    addTearDown(port.close);
  });

  List<String> ids(List<Track> tracks) => [for (final t in tracks) t.id];
  List<String> playing() => ids(port.queue!.playbackTracks);

  /// Plays [tracks] from [index] as a context, the way a tap on a list does,
  /// and lets the engine report it playing. Up next of the queue playing
  /// goes along, as the engine would load it.
  Future<void> play(List<Track> tracks, {int index = 0}) async {
    final loads = port.loadedQueues.length;
    bloc.add(
      PlayTrackRequested(
        tracks[index],
        contextQueue: tracks,
        contextIndex: index,
      ),
    );
    await pumpEventQueue();
    if (port.loadedQueues.length == loads) {
      port.queue = Queue.fromTracks(tracks, startIndex: index);
    }
    port.status.add(PlaybackStatus.playing);
    await pumpEventQueue();
    expect(bloc.state, isA<PlayerActive>());
  }

  /// The engine moving on to [index] by itself (a song ending).
  Future<void> moveTo(int index) async {
    port.queue = port.queue!.jumpTo(index);
    port.queueCtrl.add(port.queue!);
    port.track.add(port.queue!.currentTrack);
    await pumpEventQueue();
  }

  Future<void> queueNext(Track track) async {
    bloc.add(TrackQueuedNext(track));
    await pumpEventQueue();
  }

  group('a new album', () {
    setUp(() => build());

    test('keeps the songs queued by hand ahead of it', () async {
      await play(album);
      await queueNext(x);
      await play(otherAlbum);

      final loaded = port.loadedQueues.single;
      expect(loaded.play, isTrue);
      expect(ids(loaded.queue.playbackTracks), ['d', 'x', 'e']);
      expect(ids(loaded.queue.upNext), ['x']);
      expect(ids(loaded.queue.originalTracks), ['d', 'e']);
      expect(notices, isEmpty, reason: 'nothing to undo');
    });

    test('with nothing queued by hand, loads as before', () async {
      await play(album);
      await play(otherAlbum);
      expect(port.lastSetQueue!.tracks, otherAlbum);
      expect(port.loadedQueues, isEmpty);
    });

    test('the song playing, though queued by hand, is replaced', () async {
      await play(album);
      await queueNext(x);
      await queueNext(y); // a y x b c
      await moveTo(1);
      await play(otherAlbum);
      expect(ids(port.loadedQueues.last.queue.playbackTracks), ['d', 'x', 'e']);
    });

    test('a song played alone keeps them too, in order', () async {
      await play(album);
      await queueNext(x);
      bloc.add(PlayTrackRequested(d));
      await pumpEventQueue();
      final loaded = port.loadedQueues.single.queue;
      expect(ids(loaded.playbackTracks), ['d', 'x']);
      expect(loaded.shuffleEnabled, isFalse);
    });

    test('shuffled, they still come right after its first song', () async {
      await play(album);
      await queueNext(x);
      bloc.add(
        PlayTrackRequested(
          e,
          contextQueue: otherAlbum,
          contextIndex: 1,
          shuffle: true,
        ),
      );
      await pumpEventQueue();
      final loaded = port.loadedQueues.single.queue;
      expect(loaded.shuffleEnabled, isTrue);
      expect(loaded.currentTrack, e);
      expect(ids(loaded.upNext), ['x']);
    });

    test('a queue set from a list keeps them as well', () async {
      await play(album);
      await queueNext(x);
      bloc.add(QueueSetRequested(otherAlbum, startIndex: 1));
      await pumpEventQueue();
      expect(ids(port.loadedQueues.single.queue.playbackTracks), [
        'd',
        'e',
        'x',
      ]);
    });

    test('after the player was dismissed, none are kept', () async {
      await play(album);
      await queueNext(x);
      bloc.add(const PlayerDismissed());
      await pumpEventQueue();
      bloc.add(PlayTrackRequested(d, contextQueue: otherAlbum));
      await pumpEventQueue();
      expect(port.loadedQueues, isEmpty);
      expect(port.lastSetQueue!.tracks, otherAlbum);
    });
  });

  group('queueing', () {
    setUp(() => build());

    test('Add to queue goes to the end of Up next, before the album', () async {
      await play(album);
      bloc.add(TrackAddedToQueue(x));
      await pumpEventQueue();
      bloc.add(TrackAddedToQueue(y));
      await pumpEventQueue();
      expect(playing(), ['a', 'x', 'y', 'b', 'c']);
      expect(ids(port.queue!.upNext), ['x', 'y']);
    });

    test('Play next goes on top of Up next', () async {
      await play(album);
      bloc.add(TrackAddedToQueue(x));
      await pumpEventQueue();
      await queueNext(y);
      expect(playing(), ['a', 'y', 'x', 'b', 'c']);
    });

    test('a whole album added to the queue goes after Up next', () async {
      await play(album);
      await queueNext(x);
      bloc.add(TracksQueued([d, e], next: false));
      await pumpEventQueue();
      expect(playing(), ['a', 'x', 'd', 'e', 'b', 'c']);
      expect(ids(port.queue!.upNext), ['x', 'd', 'e']);
    });

    test('a song never moves from one part to the other', () async {
      await play(album);
      await queueNext(x); // a x b c
      bloc.add(const QueueItemMoved(oldIndex: 1, newIndex: 3, trackId: 'x'));
      await pumpEventQueue();
      expect(playing(), ['a', 'x', 'b', 'c']);
      bloc.add(const QueueItemMoved(oldIndex: 3, newIndex: 2, trackId: 'c'));
      await pumpEventQueue();
      expect(playing(), ['a', 'x', 'c', 'b']);
    });

    test('Clear empties Up next and leaves the album', () async {
      await play(album);
      await queueNext(x);
      await queueNext(y);
      bloc.add(const UpNextCleared());
      await pumpEventQueue();
      expect(playing(), ['a', 'b', 'c']);
      expect(port.queueEdits.where((e) => e.startsWith('start remove')), [
        'start remove 1-3',
      ], reason: 'one edit');
    });

    test('a removed album song put back returns to the album', () async {
      await play(album);
      await queueNext(x); // a x b c
      const removal = TrackRemovedFromQueue(index: 2, trackId: 'b');
      bloc.add(removal);
      await pumpEventQueue();
      bloc.add(TrackAddedToQueue(b, index: 2, byHand: false, undoing: removal));
      await pumpEventQueue();
      expect(playing(), ['a', 'x', 'b', 'c']);
      expect(ids(port.queue!.upNext), ['x']);
      expect(ids(port.queue!.originalTracks), ['a', 'b', 'c']);
    });
  });

  group('once played', () {
    setUp(() => build());

    test('a song queued by hand leaves the queue', () async {
      await play(album);
      await queueNext(y);
      await queueNext(x); // a x y b c
      await moveTo(1);
      expect(playing(), ['a', 'x', 'y', 'b', 'c'], reason: 'still playing');
      await moveTo(2);
      expect(playing(), ['a', 'y', 'b', 'c']);
      expect(port.queue!.currentTrack, y);
      await moveTo(2);
      expect(playing(), ['a', 'b', 'c']);
      expect(port.queue!.currentTrack, b);
    });

    test('repeat all brings back the album only', () async {
      await play(album, index: 2);
      bloc.add(const RepeatModeChangeRequested(RepeatMode.all));
      port.queue = port.queue!.setRepeatMode(RepeatMode.all);
      await queueNext(x); // a b c x
      await moveTo(3);
      await moveTo(0);
      expect(playing(), ['a', 'b', 'c']);
    });

    test('a rejected removal is not tried again for the same song', () async {
      await play(album);
      await queueNext(x);
      await queueNext(y); // a y x b c
      port.failEdits = true;
      await moveTo(2);
      final tries = port.queueEdits.where((e) => e.startsWith('start remove'));
      expect(tries, hasLength(1));
      port.queueCtrl.add(port.queue!);
      await pumpEventQueue();
      expect(
        port.queueEdits.where((e) => e.startsWith('start remove')),
        hasLength(1),
      );
    });
  });

  group('moving around', () {
    setUp(() => build());

    test('Previous keeps Up next coming next', () async {
      await play(album, index: 1);
      await queueNext(x); // a b x c
      bloc.add(const SkipPreviousRequested());
      await pumpEventQueue();
      final loaded = port.loadedQueues.single;
      expect(ids(loaded.queue.playbackTracks), ['a', 'x', 'b', 'c']);
      expect(loaded.queue.currentTrack, a);
      expect(loaded.play, isTrue);
    });

    test('Previous from the first song queued by hand goes back to the '
        'album, as it is', () async {
      await play(album, index: 1);
      await queueNext(x); // a b x c
      await moveTo(2);
      bloc.add(const SkipPreviousRequested());
      await pumpEventQueue();
      expect(port.skipPreviousCalls, 1);
      expect(port.loadedQueues, isEmpty);
    });

    test('without Up next, Previous is the engine\'s', () async {
      await play(album, index: 1);
      bloc.add(const SkipPreviousRequested());
      await pumpEventQueue();
      expect(port.skipPreviousCalls, 1);
    });

    test('a jump into Up next stays in place', () async {
      await play(album);
      await queueNext(y);
      await queueNext(x); // a x y b c
      bloc.add(const QueueIndexRequested(2));
      await pumpEventQueue();
      expect(port.indexJumps, [2]);
      expect(port.loadedQueues, isEmpty);
      // The engine there, the song skipped is spent.
      await moveTo(2);
      expect(playing(), ['a', 'y', 'b', 'c']);
    });

    test('a jump whose song moved meanwhile is dropped', () async {
      await play(album);
      await queueNext(x); // a x b c
      bloc.add(const QueueIndexRequested(2, trackId: 'c'));
      await pumpEventQueue();
      expect(port.indexJumps, isEmpty);
      bloc.add(const QueueIndexRequested(2, trackId: 'b'));
      await pumpEventQueue();
      expect(port.indexJumps, [2]);
    });

    test('a jump past Up next takes it along', () async {
      await play(album);
      await queueNext(x); // a x b c
      bloc.add(const QueueIndexRequested(3));
      await pumpEventQueue();
      final loaded = port.loadedQueues.single.queue;
      expect(ids(loaded.playbackTracks), ['a', 'b', 'c', 'x']);
      expect(loaded.currentTrack, c);
    });
  });

  group('the same album', () {
    setUp(() => build());

    test('another of its songs plays in the current queue', () async {
      await play(album);
      await queueNext(x); // a x b c
      final setQueues = port.setQueueCalls;

      bloc.add(PlayTrackRequested(b, contextQueue: album, contextIndex: 1));
      await pumpEventQueue();
      expect(port.setQueueCalls, setQueues);
      final loaded = port.loadedQueues.single.queue;
      expect(ids(loaded.playbackTracks), ['a', 'b', 'x', 'c']);
      expect(loaded.currentTrack, b);
    });

    test('its copy in Up next is not the one played', () async {
      await play(album);
      await queueNext(c); // a c(by hand) b c
      bloc.add(PlayTrackRequested(c, contextQueue: album, contextIndex: 2));
      await pumpEventQueue();
      final loaded = port.loadedQueues.single.queue;
      expect(ids(loaded.playbackTracks), ['a', 'b', 'c', 'c']);
      expect(loaded.currentIndex, 2);
      expect(loaded.queuedByHand, [false, false, false, true]);
    });

    test('the current song starts over', () async {
      await play(album);
      await queueNext(x);
      bloc.add(PlayTrackRequested(a, contextQueue: album));
      await pumpEventQueue();
      expect(port.seeks, [Duration.zero]);
      expect(port.loadedQueues, isEmpty);
    });

    test('a song removed from the queue makes it new, Up next kept', () async {
      await play(album);
      await queueNext(x);
      bloc.add(const TrackRemovedFromQueue(index: 2, trackId: 'b'));
      await pumpEventQueue();

      bloc.add(PlayTrackRequested(b, contextQueue: album, contextIndex: 1));
      await pumpEventQueue();
      expect(ids(port.loadedQueues.single.queue.playbackTracks), [
        'a',
        'b',
        'x',
        'c',
      ]);
      expect(notices, isEmpty);
    });
  });

  group('the session', () {
    test('saves Up next and restores it', () async {
      await build(library: _Library([a, b, c, x]));
      await play(album);
      await queueNext(x);
      port.position.add(const Duration(seconds: 6));
      await pumpEventQueue();
      final saved = store.load()!;
      expect(saved.playbackTrackIds, ['a', 'x', 'b', 'c']);
      expect(saved.upNextIndexes, [1]);

      final port2 = FakeAudioPort();
      addTearDown(port2.close);
      final bloc2 = buildTestPlayerBloc(
        port2,
        PlaybackSessionStore(await SharedPreferences.getInstance()),
        library: _Library([a, b, c, x]),
      );
      addTearDown(bloc2.close);
      bloc2.add(const RestorePlaybackSessionRequested());
      await pumpEventQueue();
      final queue = port2.restoredQueue!;
      expect(ids(queue.playbackTracks), ['a', 'x', 'b', 'c']);
      expect(ids(queue.upNext), ['x']);
      expect(ids(queue.originalTracks), ['a', 'b', 'c']);
    });

    test(
      'a session saved before Up next restores, all of it the album',
      () async {
        await store.save(
          const PlaybackSessionSnapshot(
            currentTrackId: 'a',
            originalTrackIds: ['a', 'x', 'b'],
            playbackTrackIds: ['a', 'x', 'b'],
            currentIndex: 0,
            positionMs: 0,
            wasPlaying: false,
            shuffleEnabled: false,
            repeatMode: RepeatMode.off,
            volume: 1,
            speed: 1,
          ),
        );
        await build(library: _Library([a, x, b]));
        bloc.add(const RestorePlaybackSessionRequested());
        await pumpEventQueue();
        final queue = port.restoredQueue!;
        expect(ids(queue.playbackTracks), ['a', 'x', 'b']);
        expect(queue.upNext, isEmpty);
        expect(ids(queue.originalTracks), ['a', 'x', 'b']);
      },
    );

    test('a song gone from the library leaves Up next in step', () async {
      await store.save(
        const PlaybackSessionSnapshot(
          currentTrackId: 'b',
          originalTrackIds: ['a', 'b', 'c'],
          playbackTrackIds: ['a', 'gone', 'b', 'x', 'c'],
          upNextIndexes: [3],
          currentIndex: 2,
          positionMs: 0,
          wasPlaying: false,
          shuffleEnabled: false,
          repeatMode: RepeatMode.off,
          volume: 1,
          speed: 1,
        ),
      );
      await build(library: _Library([a, b, c, x]));
      bloc.add(const RestorePlaybackSessionRequested());
      await pumpEventQueue();
      final queue = port.restoredQueue!;
      expect(ids(queue.playbackTracks), ['a', 'b', 'x', 'c']);
      expect(queue.currentTrack, b);
      expect(ids(queue.upNext), ['x']);
    });
  });
}
