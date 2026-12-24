import 'package:isar_plus/isar_plus.dart';

part 'track_loudness_model.g.dart';

/// How loud a song is, measured once in its file. Apart from the tracks,
/// which the lists load whole, and from the edges, measured for another
/// setting.
@collection
class TrackLoudnessModel {
  /// The song's id, as the library names it.
  late String id;

  /// The file measured, by its size and last change: another file under
  /// the same id is measured again.
  late int size;
  int? modifiedMs;

  /// Its integrated loudness (LUFS); null when the file could not be read
  /// or is silent: remembered, so it is not decoded again on every play.
  double? lufs;

  late DateTime analyzedAt;
}
