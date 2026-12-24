import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/loudness_reading.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/services/loudness_meter.dart';
import 'package:troona/features/player/domain/services/volume_leveler.dart';

import '../../../helpers/fake_player.dart';

/// The power, K-weighted, of a full scale 1 kHz sine on one channel: the
/// K filter lifts 1 kHz by 0.691 dB, which BS.1770's offset takes back.
final _fullScaleSine = 0.5 * math.pow(10, 0.0691).toDouble();

/// The power of a constant level of [lufs].
double _power(double lufs) => math.pow(10, (lufs + 0.691) / 10).toDouble();

Track _albumTrack(String id, int number, {int album = 7}) =>
    testTrack(id, durationMs: 180000)
      ..albumId = album
      ..trackNumber = number;

void main() {
  group('LoudnessMeter', () {
    test('a full scale 1 kHz sine on one channel is -3.01 LUFS', () {
      final lufs = LoudnessMeter.integrated(List.filled(40, _fullScaleSine));
      expect(lufs, closeTo(-3.01, 0.01));
    });

    test('a constant level reads as itself', () {
      expect(
        LoudnessMeter.integrated(List.filled(30, _power(-14))),
        closeTo(-14, 1e-9),
      );
    });

    test('silence, or under one block of 400 ms, has no loudness', () {
      expect(LoudnessMeter.integrated(List.filled(50, 0)), isNull);
      expect(LoudnessMeter.integrated(List.filled(3, _power(-10))), isNull);
      expect(LoudnessMeter.integrated(const []), isNull);
    });

    test('silence around the music does not pull it down', () {
      final lufs = LoudnessMeter.integrated([
        ...List.filled(100, 0.0),
        ...List.filled(200, _power(-12)),
        ...List.filled(100, 0.0),
      ]);
      // Only the four blocks straddling each edge count a little less.
      expect(lufs, closeTo(-12, 0.3));
    });

    test('a quiet passage 20 LU under the rest is left out', () {
      final lufs = LoudnessMeter.integrated([
        ...List.filled(50, _power(-10)),
        ...List.filled(50, _power(-30)),
      ]);
      expect(lufs, closeTo(-10.1, 0.1));
    });

    test('a passage 5 LU under the rest still counts', () {
      final lufs = LoudnessMeter.integrated([
        ...List.filled(50, _power(-10)),
        ...List.filled(50, _power(-15)),
      ]);
      expect(lufs, lessThan(-11));
      expect(lufs, greaterThan(-14));
    });

    test('a value that is not a power is taken as nothing', () {
      final lufs = LoudnessMeter.integrated([
        double.nan,
        -1,
        ...List.filled(20, _power(-14)),
      ]);
      expect(lufs, closeTo(-14, 0.5));
    });
  });

  group('LoudnessGain', () {
    test('a song louder than the target is turned down to it', () {
      expect(LoudnessGain.factorFor(-8), closeTo(0.501, 0.001));
      expect(LoudnessGain.factorFor(-14), 1);
    });

    test('a quieter song, or one not measured, stays at 1', () {
      expect(LoudnessGain.factorFor(-20), 1);
      expect(LoudnessGain.factorFor(null), 1);
      expect(LoudnessGain.factorFor(double.negativeInfinity), 1);
    });
  });

  group('VolumeLeveler', () {
    final known = <String, LoudnessReading>{};
    var enabled = true;
    late VolumeLeveler leveler;

    setUp(() {
      known.clear();
      enabled = true;
      leveler = VolumeLeveler(
        known: (t) => known[t.id],
        enabled: () => enabled,
      );
    });

    /// What the last song [play]ed handed on.
    LevelCarry? lastCarry;

    /// Plays [queue] at [indexes] in turn, from [carry] (anew by default),
    /// keeping what each song hands on as the player does: the factors.
    List<double> play(Queue queue, List<int> indexes, [LevelCarry? carry]) {
      final factors = <double>[];
      for (final i in indexes) {
        final levelling = leveler.levelAt(queue, i, carry);
        factors.add(levelling.factor);
        carry = levelling.carry;
      }
      lastCarry = carry;
      return factors;
    }

    test('a song alone gets its own factor; unknown, 1', () {
      final a = testTrack('a', durationMs: 1)..albumId = 1;
      final b = testTrack('b', durationMs: 1)..albumId = 2;
      known['a'] = const LoudnessReading(-8);
      expect(play(Queue.fromTracks([a, b]), [0, 1]), [
        closeTo(0.501, 0.001),
        1,
      ]);
    });

    test('turned off, every song plays at 1 and hands nothing on', () {
      final a = testTrack('a', durationMs: 1);
      known['a'] = const LoudnessReading(-8);
      enabled = false;
      final levelling = leveler.levelAt(Queue.fromTracks([a]), 0, null);
      expect(levelling.factor, 1);
      expect(levelling.carry, isNull);
    });

    test('songs that follow on an album share the loudest one\'s factor', () {
      final tracks = [for (var i = 1; i <= 3; i++) _albumTrack('$i', i)];
      known
        ..['1'] = const LoudnessReading(-20)
        ..['2'] = const LoudnessReading(-8)
        ..['3'] = const LoudnessReading(-12);
      final loudest = LoudnessGain.factorFor(-8);
      expect(play(Queue.fromTracks(tracks), [0, 1, 2]), [
        loudest,
        loudest,
        loudest,
      ]);
    });

    test('a run not all known plays at the factor of its first song, and '
        'keeps it when the rest becomes known', () {
      final tracks = [_albumTrack('1', 1), _albumTrack('2', 2)];
      final queue = Queue.fromTracks(tracks);
      known['1'] = const LoudnessReading(-11);
      final first = leveler.levelAt(queue, 0, null);
      expect(first.factor, LoudnessGain.factorFor(-11));
      known['2'] = const LoudnessReading(-6);
      expect(leveler.levelAt(queue, 1, first.carry).factor, first.factor);
    });

    test('started anew, the same album is decided again', () {
      final album = [_albumTrack('1', 1), _albumTrack('2', 2)];
      expect(play(Queue.fromTracks(album), [0]), [1]);
      known
        ..['1'] = const LoudnessReading(-8)
        ..['2'] = const LoudnessReading(-8);
      expect(play(Queue.fromTracks(album), [0]), [LoudnessGain.factorFor(-8)]);
    });

    test('a jump within the run decides it again; playing on keeps it', () {
      final album = [for (var i = 1; i <= 4; i++) _albumTrack('$i', i)];
      final queue = Queue.fromTracks(album);
      final first = play(queue, [0, 1]);
      expect(first, [1, 1]);
      final carry = lastCarry;
      for (final t in album) {
        known[t.id] = const LoudnessReading(-8);
      }
      expect(play(queue, [3], carry), [LoudnessGain.factorFor(-8)]);
      expect(play(queue, [2], carry), [1]);
    });

    test('a song only prepared hands nothing on: what it would carry is '
        'the caller\'s to keep', () {
      final album = [for (var i = 1; i <= 3; i++) _albumTrack('$i', i)];
      final queue = Queue.fromTracks(album);
      final playing = leveler.levelAt(queue, 0, null);
      // Song 2 prepared, the transition dropped, the album measured.
      leveler.levelAt(queue, 1, playing.carry);
      for (final t in album) {
        known[t.id] = const LoudnessReading(-8);
      }
      // Song 2 follows song 1 after all: the run goes on.
      expect(leveler.levelAt(queue, 1, playing.carry).factor, 1);
    });

    test('songs queued by hand play at their own factor; the album around '
        'them goes on', () {
      final album = [for (var i = 1; i <= 4; i++) _albumTrack('$i', i)];
      final x = testTrack('x', durationMs: 1)..albumId = 99;
      for (final t in album) {
        known[t.id] = const LoudnessReading(-14);
      }
      known
        ..['1'] = const LoudnessReading(-6)
        ..['x'] = const LoudnessReading(-8);
      // A new album with x in Up next: 1, x, 2, 3, 4.
      final queue = Queue.fromTracks(album, upNext: [x]);
      final album6 = LoudnessGain.factorFor(-6);
      expect(play(queue, [0, 1, 2]), [
        album6,
        LoudnessGain.factorFor(-8),
        album6,
      ]);
      // x spent and taken out meanwhile: song 3 still carries on.
      final without = Queue.fromTracks(album, startIndex: 1);
      expect(play(without, [2], lastCarry), [album6]);
    });

    test('a song played alone then the album in order carries its '
        'factor on', () {
      final album = [for (var i = 1; i <= 3; i++) _albumTrack('$i', i)];
      known['2'] = const LoudnessReading(-10);
      // Song 2 played shuffled among others: a run of one.
      final shuffled = Queue.fromTracks([album[1], album[0]]);
      play(shuffled, [0]);
      for (final t in album) {
        known[t.id] = const LoudnessReading(-6);
      }
      // Shuffle off: song 3 follows song 2.
      expect(play(Queue.fromTracks(album, startIndex: 1), [2], lastCarry), [
        LoudnessGain.factorFor(-10),
      ]);
    });

    test('songs of one album out of order are each their own', () {
      final tracks = [_albumTrack('1', 1), _albumTrack('3', 3)];
      known
        ..['1'] = const LoudnessReading(-20)
        ..['3'] = const LoudnessReading(-8);
      expect(play(Queue.fromTracks(tracks), [0, 1]), [
        1,
        LoudnessGain.factorFor(-8),
      ]);
    });

    test('an index out of the queue plays at 1', () {
      final queue = Queue.fromTracks([testTrack('a', durationMs: 1)]);
      expect(leveler.levelAt(queue, 1, null).factor, 1);
      expect(leveler.levelAt(queue, -1, null).factor, 1);
    });
  });
}
