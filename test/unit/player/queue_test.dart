import 'package:flutter_test/flutter_test.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/entities/repeat_mode.dart';

void main() {
  final a = _track('a'), b = _track('b'), c = _track('c'), d = _track('d');
  List<String> ids(List<Track> tracks) => [for (final t in tracks) t.id];

  group('two layers', () {
    final x = _track('x'), y = _track('y');
    List<bool> flags(Queue q) => q.queuedByHand;

    test('a queue from tracks has no song queued by hand', () {
      final queue = Queue.fromTracks([a, b, c], startIndex: 1);
      expect(flags(queue), [false, false, false]);
      expect(queue.upNext, isEmpty);
      expect(queue.upNextEnd, 2);
    });

    test('a new context keeps up next right after its first song', () {
      final queue = Queue.fromTracks([a, b, c], startIndex: 1, upNext: [x, y]);
      expect(ids(queue.playbackTracks), ['a', 'b', 'x', 'y', 'c']);
      expect(flags(queue), [false, false, true, true, false]);
      expect(ids(queue.originalTracks), ['a', 'b', 'c']);
      expect(queue.currentTrack, b);
      expect(ids(queue.upNext), ['x', 'y']);
      expect(queue.partOf(2), QueuePart.upNext);
      expect(queue.partOf(4), QueuePart.context);
      expect(queue.partOf(1), isNull, reason: 'playing');
      expect(queue.partOf(0), isNull, reason: 'played');
    });

    test('shuffled, up next still follows the first song', () {
      final queue = Queue.fromTracks(
        [a, b, c, d],
        startIndex: 2,
        shuffleEnabled: true,
        upNext: [x],
      );
      expect(queue.currentTrack, c);
      expect(queue.playbackTracks[1], x);
      expect(flags(queue).where((f) => f).length, 1);
      expect(queue.queuedByHand[1], isTrue);
    });

    test('songs queued by hand stay out of the context', () {
      final queue = Queue.fromTracks([a, b, c]);
      final next = queue.insertAllAt(1, [x, y], byHand: true);
      expect(ids(next.playbackTracks), ['a', 'x', 'y', 'b', 'c']);
      expect(ids(next.originalTracks), ['a', 'b', 'c']);
      expect(ids(next.upNext), ['x', 'y']);
      // Removing one leaves the context alone too.
      final removed = next.removeAt(1);
      expect(ids(removed.originalTracks), ['a', 'b', 'c']);
      expect(ids(removed.upNext), ['y']);
    });

    test('a song in both layers removed from up next stays in the context', () {
      final queue = Queue.fromTracks([a, b, c]).insertAt(1, c, byHand: true);
      final removed = queue.removeAt(1);
      expect(ids(removed.playbackTracks), ['a', 'b', 'c']);
      expect(ids(removed.originalTracks), ['a', 'b', 'c']);
    });

    test('a move keeps each entry in its layer and the context order', () {
      final queue = Queue.fromTracks([a, b, c], upNext: [x, y]);
      final moved = queue.moveItem(2, 1); // a y x b c
      expect(ids(moved.upNext), ['y', 'x']);
      expect(ids(moved.originalTracks), ['a', 'b', 'c']);
      final context = queue.moveItem(4, 3); // a x y c b
      expect(ids(context.originalTracks), ['a', 'c', 'b']);
      expect(flags(context), [false, true, true, false, false]);
    });

    group('spent', () {
      final queue = Queue.fromTracks([a, b, c], upNext: [x, y]);
      // a x y b c

      test('a song queued by hand is not spent while it plays', () {
        expect(queue.jumpTo(1).spentByHand, isEmpty);
      });

      test('once the player moves on, it is', () {
        final next = queue.jumpTo(2);
        expect(next.spentByHand, [1]);
        final out = next.withoutSpent();
        expect(ids(out.playbackTracks), ['a', 'y', 'b', 'c']);
        expect(out.currentTrack, y);
        expect(queue.jumpTo(3).spentByHand, [1, 2]);
      });

      test('repeat all comes back to the context only', () {
        final last = Queue.fromTracks(
          [a, b],
          startIndex: 1,
          repeatMode: RepeatMode.all,
          upNext: [x],
        ); // a b x
        final wrapped = last.jumpTo(2).jumpTo(0);
        expect(wrapped.spentByHand, [2]);
        expect(ids(wrapped.withoutSpent().playbackTracks), ['a', 'b']);
      });

      test('Previous passes over a spent song not yet taken out', () {
        final playingY = queue.jumpTo(2); // a [x] y b c, y playing
        expect(playingY.previousIndex, 0);
        expect(playingY.keepsLayoutAt(0), isFalse);
        expect(ids(playingY.playingAt(0).playbackTracks), ['a', 'y', 'b', 'c']);
        // Past Up next, back to the album song before it.
        final atB = queue.jumpTo(3); // a x y [b] c
        expect(atB.previousIndex, 0);
      });

      test('going back from the first song queued by hand keeps it', () {
        final playing = queue.jumpTo(1);
        expect(playing.previousIndex, 0);
        final back = playing.jumpTo(0);
        expect(back.spentByHand, isEmpty);
        expect(ids(back.upNext), ['x', 'y']);
      });
    });

    group('playingAt', () {
      final queue = Queue.fromTracks(
        [a, b, c, d],
        startIndex: 1,
        upNext: [x, y],
      ); // a b x y c d

      test('a song of up next skips the ones before it, in place', () {
        final next = queue.playingAt(3);
        expect(ids(next.playbackTracks), ['a', 'b', 'y', 'c', 'd']);
        expect(next.currentTrack, y);
        expect(queue.keepsLayoutAt(3), isTrue);
      });

      test('forward into the context, up next moves after it', () {
        final next = queue.playingAt(5);
        expect(ids(next.playbackTracks), ['a', 'b', 'c', 'd', 'x', 'y']);
        expect(next.currentTrack, d);
        expect(ids(next.upNext), ['x', 'y']);
        expect(queue.keepsLayoutAt(5), isFalse);
      });

      test('back into the history, up next comes next', () {
        final next = queue.playingAt(0);
        expect(ids(next.playbackTracks), ['a', 'x', 'y', 'b', 'c', 'd']);
        expect(next.currentTrack, a);
        expect(queue.keepsLayoutAt(0), isFalse);
      });

      test('back from a song queued by hand, it plays again after', () {
        final playingX = queue.jumpTo(2); // a b [x] y c d
        final next = playingX.playingAt(0);
        expect(ids(next.playbackTracks), ['a', 'x', 'y', 'b', 'c', 'd']);
        expect(ids(next.upNext), ['x', 'y']);
        // Back to the song before it: nothing to move.
        expect(playingX.keepsLayoutAt(1), isTrue);
      });

      test('forward from a song queued by hand, it is spent', () {
        final playingY = queue.jumpTo(3).withoutSpent(); // a b [y] c d
        final next = playingY.playingAt(4);
        expect(ids(next.playbackTracks), ['a', 'b', 'c', 'd']);
        expect(next.currentTrack, d);
        expect(playingY.keepsLayoutAt(4), isTrue);
      });

      test('without up next, any jump keeps the order', () {
        final plain = Queue.fromTracks([a, b, c, d], startIndex: 1);
        for (var i = 0; i < 4; i++) {
          expect(plain.keepsLayoutAt(i), isTrue, reason: '$i');
          expect(plain.playingAt(i).playbackTracks, plain.playbackTracks);
        }
      });
    });

    group('shuffle', () {
      final queue = Queue.fromTracks(
        [a, b, c, d],
        startIndex: 1,
        upNext: [x, y],
      );

      test('shuffles the context only, up next right after the song', () {
        final shuffled = queue.toggleShuffle();
        expect(shuffled.currentTrack, b);
        expect(ids(shuffled.upNext), ['x', 'y']);
        expect(shuffled.upNextStart, 1);
        expect(ids(shuffled.playbackTracks.sublist(3))..sort(), [
          'a',
          'c',
          'd',
        ]);
        expect(ids(shuffled.originalTracks), ['a', 'b', 'c', 'd']);
      });

      test('back in order, up next after the same song', () {
        final back = queue.toggleShuffle().toggleShuffle();
        expect(ids(back.playbackTracks), ['a', 'b', 'x', 'y', 'c', 'd']);
        expect(back.currentTrack, b);
      });

      test('while a song queued by hand plays, it keeps playing', () {
        final playingX = queue.jumpTo(2);
        final shuffled = playingX.toggleShuffle();
        expect(shuffled.currentTrack, x);
        expect(shuffled.playingByHand, isTrue);
        expect(shuffled.playbackTracks.first, b, reason: 'the context song');
        expect(ids(shuffled.upNext), ['y']);
        final back = shuffled.toggleShuffle();
        expect(ids(back.playbackTracks), ['a', 'b', 'x', 'y', 'c', 'd']);
        expect(back.currentTrack, x);
      });

      test('spent entries are left out', () {
        final spent = queue.jumpTo(3).toggleShuffle(); // y playing
        expect(ids(spent.playbackTracks).where((id) => id == 'x'), isEmpty);
        expect(spent.currentTrack, y);
      });
    });
  });

  group('removeAt', () {
    final queue = Queue.fromTracks([a, b, c, d], startIndex: 2);

    test('before the current track shifts the index back', () {
      final next = queue.removeAt(0);
      expect(ids(next.playbackTracks), ['b', 'c', 'd']);
      expect(next.currentTrack, c);
    });

    test('after the current track keeps the index', () {
      final next = queue.removeAt(3);
      expect(next.currentIndex, 2);
      expect(next.currentTrack, c);
    });

    test('the current track lands on the following one', () {
      expect(queue.removeAt(2).currentTrack, d);
    });

    test('the current last track falls back to the previous one', () {
      final last = Queue.fromTracks([a, b, c], startIndex: 2);
      expect(last.removeAt(2).currentTrack, b);
    });

    test('a duplicated track removes only that occurrence', () {
      final dup = Queue.fromTracks([a, b, a, c]);
      final next = dup.removeAt(2);
      expect(ids(next.playbackTracks), ['a', 'b', 'c']);
      expect(ids(next.originalTracks), ['a', 'b', 'c']);
    });

    test('out of range is a no-op', () {
      expect(queue.removeAt(9), same(queue));
    });
  });

  group('insertAt', () {
    final queue = Queue.fromTracks([a, b, c], startIndex: 1);

    test('before the current track shifts the index forward', () {
      final next = queue.insertAt(0, d);
      expect(ids(next.playbackTracks), ['d', 'a', 'b', 'c']);
      expect(next.currentTrack, b);
    });

    test('after the current track keeps the index', () {
      final next = queue.insertAt(2, d);
      expect(ids(next.playbackTracks), ['a', 'b', 'd', 'c']);
      expect(ids(next.originalTracks), ['a', 'b', 'd', 'c']);
      expect(next.currentTrack, b);
    });

    test('undoes a removal exactly', () {
      final removed = queue.removeAt(2);
      final restored = removed.insertAt(2, c);
      expect(ids(restored.playbackTracks), ids(queue.playbackTracks));
      expect(ids(restored.originalTracks), ids(queue.originalTracks));
      expect(restored.currentIndex, queue.currentIndex);
    });

    test('shuffled, appends to the original order', () {
      final shuffled = queue.toggleShuffle();
      final next = shuffled.insertAt(1, d);
      expect(next.playbackTracks[1], d);
      expect(next.originalTracks.last, d);
      expect(next.currentTrack, shuffled.currentTrack);
    });
  });

  group('insertAllAt', () {
    final queue = Queue.fromTracks([a, b, c], startIndex: 1);
    final x = _track('x');

    test('before the current track shifts the index by all of them', () {
      final next = queue.insertAllAt(0, [d, x]);
      expect(ids(next.playbackTracks), ['d', 'x', 'a', 'b', 'c']);
      expect(next.currentTrack, b);
    });

    test('after it, in their order, the original order alike', () {
      final next = queue.insertAllAt(2, [d, x]);
      expect(ids(next.playbackTracks), ['a', 'b', 'd', 'x', 'c']);
      expect(ids(next.originalTracks), ['a', 'b', 'd', 'x', 'c']);
      expect(next.currentTrack, b);
    });

    test('shuffled, appends them to the original order', () {
      final shuffled = queue.toggleShuffle();
      final next = shuffled.insertAllAt(1, [d, x]);
      expect(ids(next.playbackTracks.sublist(1, 3)), ['d', 'x']);
      expect(ids(next.originalTracks).sublist(3), ['d', 'x']);
      expect(next.currentTrack, shuffled.currentTrack);
    });

    test('none: the same queue', () {
      expect(queue.insertAllAt(1, const []), same(queue));
    });
  });

  group('moveItem', () {
    final queue = Queue.fromTracks([a, b, c, d], startIndex: 1);

    test('moving the current track follows it', () {
      final next = queue.moveItem(1, 3);
      expect(ids(next.playbackTracks), ['a', 'c', 'd', 'b']);
      expect(next.currentTrack, b);
    });

    test('moving a played track after the current one', () {
      final next = queue.moveItem(0, 2);
      expect(ids(next.playbackTracks), ['b', 'c', 'a', 'd']);
      expect(next.currentTrack, b);
    });

    test('moving an upcoming track before the current one', () {
      final next = queue.moveItem(3, 0);
      expect(ids(next.playbackTracks), ['d', 'a', 'b', 'c']);
      expect(next.currentTrack, b);
    });

    test('reordering without shuffle survives a shuffle round trip', () {
      final moved = queue.moveItem(3, 2); // a b d c
      final roundTrip = moved.toggleShuffle().toggleShuffle();
      expect(ids(roundTrip.playbackTracks), ['a', 'b', 'd', 'c']);
      expect(roundTrip.currentTrack, b);
    });
  });
}

Track _track(String id) => Track(
  id: id,
  title: 'Title $id',
  artist: 'Artist',
  artistId: 1,
  album: 'Album',
  albumId: 1,
  path: '/music/$id.mp3',
  uri: 'content://$id',
  size: 1,
  durationMs: 180000,
  fileName: '$id.mp3',
);
