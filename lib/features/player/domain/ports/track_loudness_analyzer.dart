import 'package:troona/features/library/domain/entities/track.dart';

/// Decodes a song's file into its K-weighted power per
/// `LoudnessMeter.segment`.
abstract interface class TrackLoudnessAnalyzer {
  /// [track]'s powers. Throws `UnreadableTrack` when its file cannot be
  /// decoded (worth remembering); any other error is passing (no platform
  /// to ask, a timeout), worth trying again later.
  Future<List<double>> powersOf(Track track);
}
