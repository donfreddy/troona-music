import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/loudness_reading.dart';

/// How loud songs are, measured once per file.
abstract interface class TrackLoudnessRepository {
  /// [track]'s loudness: stored, or measured in its file now (seconds) and
  /// stored. Null when it could not be measured this time; a reading with
  /// no level for a file that cannot be read, or is silent.
  Future<LoudnessReading?> loudnessOf(Track track);

  /// [track]'s loudness when already stored for its file; null otherwise.
  /// Synchronous: read as a song starts.
  LoudnessReading? storedOf(Track track);
}
