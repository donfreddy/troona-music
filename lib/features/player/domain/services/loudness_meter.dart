import 'dart:math' as math;

/// A song's integrated loudness, as ITU-R BS.1770 measures it (the LUFS of
/// EBU R 128 and of the streaming services), from its K-weighted power per
/// [segment] decoded on the platform.
///
/// Each power is the mean square of the filtered samples over a segment,
/// summed over the channels. Blocks of 400 ms overlapping by 75 % are four
/// segments in a row; those below [absoluteGate], then those more than
/// [relativeGate] below the mean of the rest, are left out, so silence and
/// quiet passages do not pull a song down.
abstract final class LoudnessMeter {
  /// The length of each power handed in.
  static const segment = Duration(milliseconds: 100);

  /// Blocks quieter than this are silence (LUFS).
  static const absoluteGate = -70.0;

  /// Blocks this far below the song's level are left out (LU).
  static const relativeGate = -10.0;

  static const _segmentsPerBlock = 4;

  /// The integrated loudness in LUFS; null when no block is loud enough to
  /// count (silence, or a file under 400 ms).
  static double? integrated(List<double> powers) {
    if (powers.length < _segmentsPerBlock) return null;
    final blocks = <double>[];
    for (var i = 0; i + _segmentsPerBlock <= powers.length; i++) {
      var sum = 0.0;
      for (var j = i; j < i + _segmentsPerBlock; j++) {
        final p = powers[j];
        if (p.isFinite && p > 0) sum += p;
      }
      blocks.add(sum / _segmentsPerBlock);
    }
    final audible = [
      for (final z in blocks)
        if (z > 0 && loudnessOf(z) > absoluteGate) z,
    ];
    if (audible.isEmpty) return null;
    final threshold = loudnessOf(_mean(audible)) + relativeGate;
    final kept = [
      for (final z in audible)
        if (loudnessOf(z) > threshold) z,
    ];
    return loudnessOf(_mean(kept.isEmpty ? audible : kept));
  }

  /// The loudness of a block whose power is [z].
  static double loudnessOf(double z) => -0.691 + 10 * math.log(z) / math.ln10;

  static double _mean(List<double> values) =>
      values.reduce((a, b) => a + b) / values.length;
}

/// How much a song is turned down to sound as loud as the others.
abstract final class LoudnessGain {
  /// The level songs are brought down to (LUFS), the streaming services'.
  static const target = -14.0;

  /// The volume factor for a song measured at [lufs]: below 1 for a song
  /// louder than [target], 1 otherwise (a player's volume cannot go above
  /// 1, so a quiet song is never raised) and when it is not known.
  static double factorFor(double? lufs, {double target = target}) {
    if (lufs == null || !lufs.isFinite) return 1;
    final db = math.min(0.0, target - lufs);
    return math.pow(10, db / 20).toDouble();
  }
}
