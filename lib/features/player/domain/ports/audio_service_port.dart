import 'package:dartz/dartz.dart';
import 'package:troona/core/error/failures.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/playback_state.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/entities/repeat_mode.dart';

/// Port (interface) between the Domain layer and the concrete audio engine.
///
/// The Domain never imports `just_audio` or `audio_service` directly.
/// [JustAudioAdapter] implements this contract.
///
/// All streams must emit an initial value immediately
/// (use a BehaviorSubject or a seeded StreamController).
abstract interface class AudioServicePort {
  /// Fade-out of a normal pause.
  static const pauseFade = Duration(milliseconds: 300);

  // ── Streams (real-time observation) ─────────────────────────────────────────

  /// Current playback position, emitted at ~60 fps during playback.
  Stream<Duration> get positionStream;

  /// Buffered position (network / disk read-ahead).
  Stream<Duration> get bufferedPositionStream;

  /// Playback status (playing, paused, buffering, stopped).
  Stream<PlaybackStatus> get statusStream;

  /// Currently loaded track; null when nothing is loaded.
  Stream<Track?> get currentTrackStream;

  /// Duration of the current track.
  Stream<Duration> get durationStream;

  /// Full queue state.
  Stream<Queue> get queueStream;

  /// Current volume (0.0 – 1.0).
  Stream<double> get volumeStream;

  /// Current playback speed (1.0 is normal).
  Stream<double> get speedStream;

  /// Errors raised while playing, after the load call returned.
  Stream<Failure> get errorStream;

  // ── Synchronous snapshots ────────────────────────────────────────────────────

  PlaybackStatus get currentStatus;
  Track? get currentTrack;
  Duration get currentPosition;
  Duration get currentDuration;
  Queue? get currentQueue;

  // ── Commands ─────────────────────────────────────────────────────────────────

  /// Loads and plays [track]. Initialises the queue when [queue] is provided.
  Future<Either<Failure, Unit>> playTrack(Track track, {Queue? queue});

  /// Pauses playback once the volume has faded out over [fade]. The user's
  /// volume is left alone. [Duration.zero] pauses at once (headphones
  /// unplugged, a call); a long fade suits the sleep timer. Resuming during
  /// the fade cancels the pause.
  Future<Either<Failure, Unit>> pause({Duration fade = pauseFade});

  /// Resumes playback.
  Future<Either<Failure, Unit>> resume();

  /// Seeks to [position].
  Future<Either<Failure, Unit>> seekTo(Duration position);

  /// Advances to the next track in the queue.
  Future<Either<Failure, Unit>> skipToNext();

  /// Returns to the previous track, Up next kept coming next (see
  /// [skipToIndex]).
  Future<Either<Failure, Unit>> skipToPrevious();

  /// Jumps to [index] in the current queue (shuffle order and original
  /// order are preserved), then plays. When moving there as the list stands
  /// would leave Up next behind, loads [Queue.playingAt] instead.
  Future<Either<Failure, Unit>> skipToIndex(int index);

  /// Replaces the queue with [tracks] and starts playback from [startIndex].
  /// [shuffle] sets the shuffle mode in the same step (the start track plays
  /// first, the rest in random order); null keeps the current mode.
  Future<Either<Failure, Unit>> setQueue(
    List<Track> tracks, {
    int startIndex = 0,
    bool? shuffle,
  });

  /// Restores an exact queue snapshot, including playback order and position.
  Future<Either<Failure, Unit>> restoreQueue(
    Queue queue, {
    required Duration position,
    required bool play,
    required double volume,
    required double speed,
  });

  /// Loads [queue] as it is (its order, its layers, its modes) and starts
  /// its current track from the start, after a short fade: a new context
  /// that keeps Up next, or a jump that moves Up next after the song jumped
  /// to. Plays when [play], else stays paused.
  Future<Either<Failure, Unit>> loadQueue(Queue queue, {required bool play});

  /// Inserts [track] at playback [index], or appends it when [index] is
  /// null: queued by hand when [byHand] (Up next), else into the context.
  Future<Either<Failure, Unit>> addToQueue(
    Track track, {
    int? index,
    bool byHand = true,
  });

  /// Inserts [tracks] at playback [index], in their order, or appends them
  /// when [index] is null: one edit, all or none. See [addToQueue].
  Future<Either<Failure, Unit>> addAllToQueue(
    List<Track> tracks, {
    int? index,
    bool byHand = true,
  });

  /// Removes the track at [index] from the queue.
  Future<Either<Failure, Unit>> removeFromQueue(int index);

  /// Removes the tracks from [start] to [end] (exclusive): one edit, all or
  /// none.
  Future<Either<Failure, Unit>> removeRangeFromQueue(int start, int end);

  /// Moves a queue item from [oldIndex] to [newIndex].
  Future<Either<Failure, Unit>> moveQueueItem(int oldIndex, int newIndex);

  /// Enables or disables shuffle mode.
  Future<Either<Failure, Unit>> setShuffleEnabled(bool enabled);

  /// Sets the repeat mode.
  Future<Either<Failure, Unit>> setRepeatMode(RepeatMode mode);

  /// Sets the volume (0.0 – 1.0).
  Future<Either<Failure, Unit>> setVolume(double volume);

  /// Sets the playback speed (0.5 – 2.0).
  Future<Either<Failure, Unit>> setSpeed(double speed);

  /// Stops playback and releases audio resources (does not stop the service).
  Future<void> stop();

  /// Full teardown: call only when the app is closing.
  Future<void> dispose();
}
