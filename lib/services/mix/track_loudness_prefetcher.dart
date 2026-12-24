import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/loudness_reading.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/repositories/track_loudness_repository.dart';
import 'package:troona/features/player/domain/services/transition_planner.dart';
import 'package:troona/services/mix/queue_analysis_prefetcher.dart';

/// Measures the loudness of the song playing, of the next, then of the rest
/// of the album run playing (the songs after it that follow on its album),
/// while [wanted] (volume levelling on); see [QueueAnalysisPrefetcher].
///
/// The run is read so the next time it plays it gets one factor for the
/// whole album (`VolumeLeveler`): the first time, it is measured while its
/// first song plays.
final class TrackLoudnessPrefetcher
    extends QueueAnalysisPrefetcher<LoudnessReading> {
  TrackLoudnessPrefetcher({
    required super.port,
    required TrackLoudnessRepository repository,
    required super.wanted,
    super.now,
  }) : super(analyze: repository.loudnessOf, targetsOf: targetsOf, kept: 256);

  /// The longest album run measured ahead.
  static const runLimit = 40;

  /// The song playing, the next, then the rest of the run playing.
  static Iterable<Track> targetsOf(Queue queue) sync* {
    yield* QueueAnalysisPrefetcher.playingAndNext(queue);
    final tracks = queue.playbackTracks;
    final index = queue.currentIndex;
    if (index < 0 || index >= tracks.length) return;
    for (
      var i = index + 1;
      i < tracks.length &&
          i <= index + runLimit &&
          TransitionPlanner.followsOnAlbum(tracks[i - 1], tracks[i]);
      i++
    ) {
      yield tracks[i];
    }
  }

  /// [track]'s loudness when it is known; null otherwise.
  LoudnessReading? loudnessOf(Track track) => known(track);
}
