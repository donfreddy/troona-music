import 'package:troona/core/error/error_handler.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/data/models/track_loudness_model.dart';
import 'package:troona/features/player/data/sources/isar_track_loudness_data_source.dart';
import 'package:troona/features/player/domain/entities/loudness_reading.dart';
import 'package:troona/features/player/domain/ports/track_edge_analyzer.dart';
import 'package:troona/features/player/domain/ports/track_loudness_analyzer.dart';
import 'package:troona/features/player/domain/repositories/track_loudness_repository.dart';
import 'package:troona/features/player/domain/services/loudness_meter.dart';

/// Reads a song's loudness from the database, or measures it in its file
/// and stores it. A file that cannot be read is remembered with no level;
/// a passing failure (no platform, a timeout) stores nothing.
final class TrackLoudnessRepositoryImpl implements TrackLoudnessRepository {
  TrackLoudnessRepositoryImpl({
    required IsarTrackLoudnessDataSource store,
    required TrackLoudnessAnalyzer analyzer,
    DateTime Function()? now,
  }) : _store = store,
       _analyzer = analyzer,
       _now = now ?? DateTime.now;

  final IsarTrackLoudnessDataSource _store;
  final TrackLoudnessAnalyzer _analyzer;
  final DateTime Function() _now;

  @override
  LoudnessReading? storedOf(Track track) {
    final TrackLoudnessModel? stored;
    try {
      stored = _store.get(track.id);
    } catch (e, st) {
      ErrorHandler.handle(e, st);
      return null;
    }
    return stored != null && _sameFile(stored, track)
        ? LoudnessReading(stored.lufs)
        : null;
  }

  @override
  Future<LoudnessReading?> loudnessOf(Track track) async {
    if (storedOf(track) case final stored?) return stored;
    final row = TrackLoudnessModel()
      ..id = track.id
      ..size = track.size
      ..modifiedMs = track.dateModified?.millisecondsSinceEpoch
      ..analyzedAt = _now();
    try {
      row.lufs = LoudnessMeter.integrated(await _analyzer.powersOf(track));
    } on UnreadableTrack {
      // Kept with no level.
    } catch (e, st) {
      ErrorHandler.handle(e, st);
      return null;
    }
    try {
      await _store.put(row);
    } catch (e, st) {
      // The reading still serves until the app closes.
      ErrorHandler.handle(e, st);
    }
    return LoudnessReading(row.lufs);
  }

  static bool _sameFile(TrackLoudnessModel row, Track track) =>
      row.size == track.size &&
      row.modifiedMs == track.dateModified?.millisecondsSinceEpoch;
}
