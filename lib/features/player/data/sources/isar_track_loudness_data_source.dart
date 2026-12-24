import 'package:isar_plus/isar_plus.dart';
import 'package:troona/features/player/data/models/track_loudness_model.dart';

/// Songs' loudness in the shared Isar database, one row per song measured.
final class IsarTrackLoudnessDataSource {
  final Isar _isar;

  IsarTrackLoudnessDataSource(this._isar);

  /// The collections this data source reads and writes.
  static final schemas = [TrackLoudnessModelSchema];

  TrackLoudnessModel? get(String trackId) =>
      _isar.trackLoudnessModels.get(trackId);

  Future<void> put(TrackLoudnessModel row) async =>
      _isar.write((isar) => isar.trackLoudnessModels.put(row));
}
