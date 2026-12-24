import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/loudness_reading.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/services/loudness_meter.dart';
import 'package:troona/features/player/domain/services/transition_planner.dart';

/// What a song that played hands on to the next: its id and the factor it
/// played at.
final class LevelCarry {
  const LevelCarry(this.id, this.factor);

  final String id;
  final double factor;
}

/// A song's volume factor, and what it hands on once it starts.
final class Levelling {
  const Levelling(this.factor, this.carry);

  /// No levelling: the factor 1, nothing handed on.
  static const none = Levelling(1, null);

  final double factor;

  /// To keep once the song starts (never when it is only prepared) and
  /// hand to [VolumeLeveler.levelAt] for the next song.
  final LevelCarry? carry;
}

/// The volume factor each song plays at, so songs sound as loud as each
/// other (Settings > Audio).
///
/// A song plays at the factor it gets as it starts, never changed while it
/// plays: a measure found later serves the next time. Songs that follow on
/// an album in the queue's context (a run; songs queued by hand left out)
/// share one factor, so the album keeps its own dynamics: the loudest
/// song's, when every song of the run is known as it starts, else the
/// factor of the song it starts on. The run carries it on from each song
/// that played to the one after it ([LevelCarry]); entered any other way
/// (a new queue, a jump, Previous) it is decided again from what is known
/// then. A song queued by hand plays at its own factor and hands on what
/// came before it, so an album around it goes on.
///
/// Holds no state: the caller keeps what a song hands on once it starts.
final class VolumeLeveler {
  VolumeLeveler({
    required LoudnessReading? Function(Track track) known,
    required bool Function() enabled,
  }) : _known = known,
       _enabled = enabled;

  final LoudnessReading? Function(Track track) _known;
  final bool Function() _enabled;

  /// The factor for the song at [index] in [queue], given what the song
  /// that played before handed on ([carry]; null when it starts anew).
  Levelling levelAt(Queue queue, int index, LevelCarry? carry) {
    final tracks = queue.playbackTracks;
    if (!_enabled() || index < 0 || index >= tracks.length) {
      return Levelling.none;
    }
    final track = tracks[index];
    if (queue.queuedByHand[index]) {
      return Levelling(_factorOf(track) ?? 1, carry);
    }
    final run = _runAround(queue, index);
    final place = run.indexOf(index);
    if (carry != null && place > 0 && tracks[run[place - 1]].id == carry.id) {
      return Levelling(carry.factor, LevelCarry(track.id, carry.factor));
    }
    final readings = [for (final i in run) _known(tracks[i])];
    final double factor;
    if (run.length > 1 && readings.every((r) => r != null)) {
      factor = readings
          .map((r) => LoudnessGain.factorFor(r!.lufs))
          .reduce((a, b) => a < b ? a : b);
    } else {
      factor = _factorOf(track) ?? 1;
    }
    return Levelling(factor, LevelCarry(track.id, factor));
  }

  /// The indexes of the run around [index], a context entry, in order.
  static List<int> _runAround(Queue queue, int index) {
    final tracks = queue.playbackTracks;
    final byHand = queue.queuedByHand;
    int? step(int from, int by) {
      for (var i = from + by; i >= 0 && i < tracks.length; i += by) {
        if (!byHand[i]) return i;
      }
      return null;
    }

    final run = [index];
    for (
      var i = index, p = step(i, -1);
      p != null && TransitionPlanner.followsOnAlbum(tracks[p], tracks[i]);
      i = p, p = step(i, -1)
    ) {
      run.insert(0, p);
    }
    for (
      var i = index, n = step(i, 1);
      n != null && TransitionPlanner.followsOnAlbum(tracks[i], tracks[n]);
      i = n, n = step(i, 1)
    ) {
      run.add(n);
    }
    return run;
  }

  double? _factorOf(Track track) => switch (_known(track)) {
    final reading? => LoudnessGain.factorFor(reading.lufs),
    null => null,
  };
}
