import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/track_edges.dart';
import 'package:troona/features/player/domain/repositories/track_edges_repository.dart';
import 'package:troona/services/mix/queue_analysis_prefetcher.dart';

/// Finds the edges of the song playing and of the next one ahead of their
/// transition, while [wanted] (crossfade and smart transitions on); see
/// [QueueAnalysisPrefetcher].
final class TrackEdgesPrefetcher extends QueueAnalysisPrefetcher<TrackEdges> {
  TrackEdgesPrefetcher({
    required super.port,
    required TrackEdgesRepository repository,
    required super.wanted,
    super.now,
  }) : super(analyze: repository.edgesOf);

  /// How long a song whose edges were not found waits before it is asked
  /// again.
  static const retryAfter = QueueAnalysisPrefetcher.retryAfter;

  /// [track]'s edges when they are known; null otherwise.
  TrackEdges? edgesOf(Track track) => known(track);
}
