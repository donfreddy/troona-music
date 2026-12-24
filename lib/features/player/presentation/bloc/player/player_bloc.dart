import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:troona/core/error/failures.dart';
import 'package:troona/core/utils/app_logger.dart';
import 'package:troona/core/utils/haptics_helper.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/library/domain/use_cases/get_tracks_by_ids_use_case.dart';
import 'package:troona/features/player/data/playback_session_store.dart';
import 'package:troona/features/player/domain/entities/playback_state.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/entities/queue_origin.dart';
import 'package:troona/features/player/domain/entities/repeat_mode.dart';
import 'package:troona/features/player/domain/ports/audio_service_port.dart';
import 'package:troona/features/player/domain/use_cases/play_track_use_case.dart';
import 'package:troona/features/player/domain/use_cases/player_use_cases.dart';

part 'player_event.dart';

part 'player_state.dart';

part 'playback_progress.dart';

part 'player_notice.dart';

@injectable
final class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  // ── Use cases ───────────────────────────────────────────────────────────────
  final PlayTrackUseCase _playTrack;
  final PauseUseCase _pause;
  final ResumeUseCase _resume;
  final SeekUseCase _seek;
  final SkipNextUseCase _skipNext;
  final SkipPreviousUseCase _skipPrevious;
  final SetQueueUseCase _setQueue;
  final AddToQueueUseCase _addToQueue;
  final RemoveFromQueueUseCase _removeFromQueue;
  final MoveQueueItemUseCase _moveQueueItem;
  final ToggleShuffleUseCase _toggleShuffle;
  final SetRepeatModeUseCase _setRepeatMode;
  final SetVolumeUseCase _setVolume;
  final SetSpeedUseCase _setSpeed;
  final SkipToIndexUseCase _skipToIndex;
  final AudioServicePort _audioServicePort;
  final PlaybackSessionStore _sessionStore;
  final GetTracksByIdsUseCase _getTracksByIds;

  /// Whether a new list keeps the shuffle mode (Settings > Audio); off, it
  /// plays in order. Read on each list.
  final bool Function() _keepShuffle;

  // ── Stream subscriptions ────────────────────────────────────────────────────
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration> _bufferedSub;
  late final StreamSubscription<Duration> _durationSub;
  late final StreamSubscription<PlaybackStatus> _statusSub;
  late final StreamSubscription<dynamic> _trackSub;
  late final StreamSubscription<Queue> _queueSub;
  late final StreamSubscription<double> _volumeSub;
  late final StreamSubscription<Failure> _errorSub;
  final StreamController<PlayerNotice> _noticesController =
      StreamController<PlayerNotice>.broadcast();

  /// One-shot error notices (e.g. unplayable track). Listen in the shell
  /// to show a toast. Does not affect player state.
  Stream<PlayerNotice> get notices => _noticesController.stream;

  int? _lastPersistedPositionSecond;

  /// Ids of the album, playlist or song the queue was last built from, its
  /// context: playing another of its songs jumps within the queue.
  List<String>? _sourceIds;

  /// Whether a [_SpentUpNextDropped] is on its way: one at a time.
  bool _droppingSpent = false;

  /// How long a song queued by hand stays in the queue once the player
  /// moved past it: the covers and titles finish sliding to the next song
  /// before the places shift under them.
  final Duration _spentDropDelay;
  Timer? _spentDropTimer;

  /// The song playing when taking spent songs out failed: not tried again
  /// before another song plays, or a rejected edit would retry forever.
  String? _spentFailedOn;

  final ValueNotifier<QueueOrigin?> _origin = ValueNotifier(null);

  /// The album, artist or playlist the queue was started from, if any. Saved
  /// with the session. Changes along with a new queue, without a state of
  /// its own.
  ValueListenable<QueueOrigin?> get origin => _origin;
  PlaybackSessionSnapshot? _restoringSnapshot;
  bool _isManualSeeking = false;

  /// Track explicitly asked for (tap, swipe, queue start) while loading.
  /// The engine re-announces its previous index while swapping sources;
  /// those stale announcements must not replace the requested track.
  String? _requestedTrackId;

  final ValueNotifier<PlaybackProgress> _progress = ValueNotifier(
    PlaybackProgress.zero,
  );

  /// Playback clock (position, buffered, duration), updated at stream rate
  /// without emitting states. Listen to it from painters or
  /// [ValueListenableBuilder]s, never from a [BlocBuilder].
  ValueListenable<PlaybackProgress> get progress => _progress;

  PlayerBloc({
    required PlayTrackUseCase playTrack,
    required PauseUseCase pause,
    required ResumeUseCase resume,
    required SeekUseCase seek,
    required SkipNextUseCase skipNext,
    required SkipPreviousUseCase skipPrevious,
    required SetQueueUseCase setQueue,
    required AddToQueueUseCase addToQueue,
    required RemoveFromQueueUseCase removeFromQueue,
    required MoveQueueItemUseCase moveQueueItem,
    required ToggleShuffleUseCase toggleShuffle,
    required SetRepeatModeUseCase setRepeatMode,
    required SetVolumeUseCase setVolume,
    required SetSpeedUseCase setSpeed,
    required SkipToIndexUseCase skipToIndex,
    required AudioServicePort audioServicePort,
    required PlaybackSessionStore sessionStore,
    required GetTracksByIdsUseCase getTracksByIds,
    bool Function()? keepShuffle,
    Duration spentDropDelay = const Duration(seconds: 1),
  }) : _playTrack = playTrack,
       _spentDropDelay = spentDropDelay,
       _pause = pause,
       _resume = resume,
       _seek = seek,
       _skipNext = skipNext,
       _skipPrevious = skipPrevious,
       _setQueue = setQueue,
       _addToQueue = addToQueue,
       _removeFromQueue = removeFromQueue,
       _moveQueueItem = moveQueueItem,
       _toggleShuffle = toggleShuffle,
       _setRepeatMode = setRepeatMode,
       _setVolume = setVolume,
       _setSpeed = setSpeed,
       _skipToIndex = skipToIndex,
       _audioServicePort = audioServicePort,
       _sessionStore = sessionStore,
       _getTracksByIds = getTracksByIds,
       _keepShuffle = keepShuffle ?? _always,
       super(const PlayerIdle()) {
    // ── Incoming streams ──────────────────────────────────
    _positionSub = audioServicePort.positionStream.listen(
      _onPositionTick,
      onError: (e) => add(_AudioErrorOccurred(e.toString())),
    );
    _bufferedSub = audioServicePort.bufferedPositionStream.listen(
      (buf) => _progress.value = _progress.value.copyWith(buffered: buf),
    );
    _durationSub = audioServicePort.durationStream.listen(
      (dur) => add(_DurationUpdated(dur)),
    );
    _statusSub = audioServicePort.statusStream.listen(
      (status) => add(_StatusChanged(status)),
      onError: (e) => add(_AudioErrorOccurred(e.toString())),
    );
    _trackSub = audioServicePort.currentTrackStream.listen(
      (track) => add(_TrackChanged(track)),
    );
    _queueSub = audioServicePort.queueStream.listen(
      (queue) => add(_QueueChanged(queue)),
    );
    _volumeSub = audioServicePort.volumeStream.listen(
      (vol) => add(_VolumeUpdated(vol)),
    );
    _errorSub = audioServicePort.errorStream.listen(
      (f) => add(_AudioErrorOccurred(f.message)),
    );

    // ── Handler registration ───────────────────────────────────────
    on<PlayTrackRequested>(_onPlayTrackRequested, transformer: droppable());
    on<PauseRequested>(_onPauseRequested, transformer: droppable());
    on<ResumeRequested>(_onResumeRequested, transformer: droppable());
    // Sequential, not droppable: a second scrub released while the first
    // seek settles must still be applied.
    on<SeekRequested>(_onSeekRequested, transformer: sequential());
    on<SkipNextRequested>(_onSkipNextRequested, transformer: droppable());
    on<SkipPreviousRequested>(
      _onSkipPreviousRequested,
      transformer: droppable(),
    );
    on<ShuffleToggleRequested>(_onShuffleToggleRequested);
    on<RepeatModeChangeRequested>(_onRepeatModeChangeRequested);
    on<VolumeChangeRequested>(_onVolumeChangeRequested);
    on<SpeedChangeRequested>(_onSpeedChangeRequested);
    on<PlayerDismissed>(_onPlayerDismissed);
    on<RestorePlaybackSessionRequested>(
      _onRestorePlaybackSessionRequested,
      transformer: droppable(),
    );
    on<QueueSetRequested>(_onQueueSetRequested, transformer: droppable());
    on<QueueIndexRequested>(_onQueueIndexRequested, transformer: droppable());
    // One handler for every edit type: sequential() only orders events
    // within a single handler.
    on<QueueEditEvent>(_onQueueEdit, transformer: sequential());

    // Internal streams: always concurrent
    on<_DurationUpdated>(_onDurationUpdated, transformer: concurrent());
    on<_StatusChanged>(_onStatusChanged, transformer: concurrent());
    on<_TrackChanged>(_onTrackChanged, transformer: concurrent());
    on<_QueueChanged>(_onQueueChanged, transformer: concurrent());
    on<_VolumeUpdated>(_onVolumeUpdated, transformer: concurrent());
    on<_AudioErrorOccurred>(_onAudioError, transformer: concurrent());
  }

  static bool _always() => true;

  /// The shuffle mode of a new list: on when asked (the Shuffle button),
  /// else the current one, or off when Settings say not to keep it.
  bool? _shuffleOf({required bool asked}) =>
      asked ? true : (_keepShuffle() ? null : false);

  // ════════════════════════════════════════════════════════════════════════════
  // HANDLERS: user commands
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _onPlayTrackRequested(
    PlayTrackRequested event,
    Emitter<PlayerState> emit,
  ) async {
    final context = event.contextQueue;
    final sourceIds = [
      for (final t in context ?? [event.track]) t.id,
    ];
    // A shuffled queue Settings do not keep shuffled is rebuilt in order,
    // even for its own source (its Play button).
    final unshuffles =
        !_keepShuffle() &&
        (_audioServicePort.currentQueue?.shuffleEnabled ?? false);
    if (context != null &&
        !event.shuffle &&
        !unshuffles &&
        await _playInQueue(event.track, sourceIds)) {
      return;
    }

    unawaited(AppHaptics.mediumImpact());
    final upNext = _upNextToKeep();
    _sourceIds = sourceIds;
    _origin.value = event.origin;

    _requestedTrackId = event.track.id;
    emit(PlayerLoading(event.track));

    final result = upNext.isNotEmpty
        ? await _loadKeepingUpNext(
            context ?? [event.track],
            startIndex: context == null ? 0 : event.contextIndex ?? 0,
            // A song played alone always turns shuffle off.
            shuffle: context == null ? false : _shuffleOf(asked: event.shuffle),
            upNext: upNext,
          )
        : context != null
        ? await _setQueue(
            SetQueueParams(
              tracks: context,
              startIndex: event.contextIndex ?? 0,
              shuffle: _shuffleOf(asked: event.shuffle),
            ),
          )
        : await _playTrack(PlayTrackParams(track: event.track));
    if (result.isLeft()) {
      emit(
        PlayerError(
          message: result.fold((f) => f.message, (_) => ''),
          lastTrack: event.track,
        ),
      );
    }
    // The active state arrives through _onTrackChanged and _onStatusChanged
  }

  /// The songs queued by hand a new context keeps ahead of it: Up next of
  /// the queue playing (the song playing is replaced, even if queued by
  /// hand). None once the player was dismissed: its queue is a dead one.
  List<Track> _upNextToKeep() {
    if (state is PlayerIdle) return const [];
    return _audioServicePort.currentQueue?.upNext ?? const [];
  }

  /// Loads [tracks] as the new context, from [startIndex], with [upNext]
  /// right after its first song. [shuffle] null keeps the current mode;
  /// repeat stays as it is.
  Future<Either<Failure, Unit>> _loadKeepingUpNext(
    List<Track> tracks, {
    required int startIndex,
    required bool? shuffle,
    required List<Track> upNext,
  }) {
    final current = _audioServicePort.currentQueue;
    return _audioServicePort.loadQueue(
      Queue.fromTracks(
        tracks,
        startIndex: startIndex,
        shuffleEnabled: shuffle ?? current?.shuffleEnabled ?? false,
        repeatMode: current?.repeatMode ?? RepeatMode.off,
        upNext: upNext,
      ),
      play: true,
    );
  }

  /// Another song of the source already playing: plays it in the current
  /// queue, which keeps Up next. The current song starts over. False when
  /// the queue's context no longer holds [track].
  Future<bool> _playInQueue(Track track, List<String> sourceIds) async {
    final current = state;
    final queue = _audioServicePort.currentQueue;
    if (current is! PlayerActive ||
        queue == null ||
        !listEquals(sourceIds, _sourceIds)) {
      return false;
    }
    final tracks = queue.playbackTracks;
    var index = -1;
    for (var i = 0; i < tracks.length; i++) {
      if (!queue.queuedByHand[i] && tracks[i].id == track.id) {
        index = i;
        break;
      }
    }
    if (index < 0) return false;
    if (index != queue.currentIndex) {
      add(QueueIndexRequested(index, trackId: track.id));
      return true;
    }
    unawaited(AppHaptics.mediumImpact());
    _setPosition(Duration.zero);
    await _seek(const SeekParams(position: Duration.zero));
    if (!current.isPlaying) await _resume();
    return true;
  }

  Future<void> _onPauseRequested(
    PauseRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is! PlayerActive) return;
    unawaited(AppHaptics.mediumImpact());
    await _pause();
  }

  Future<void> _onResumeRequested(
    ResumeRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is! PlayerActive) return;
    unawaited(AppHaptics.mediumImpact());
    await _resume();
  }

  Future<void> _onSeekRequested(
    SeekRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is! PlayerActive) return;
    _isManualSeeking = true;
    try {
      // Optimistic update
      _setPosition(event.position);
      await _seek(SeekParams(position: event.position));
    } finally {
      // Short delay to ignore the last stale position events from the stream
      await Future<void>.delayed(const Duration(milliseconds: 150));
      _isManualSeeking = false;
    }
  }

  Future<void> _onSkipNextRequested(
    SkipNextRequested event,
    Emitter<PlayerState> emit,
  ) async {
    unawaited(AppHaptics.lightImpact());
    await _skipNext();
  }

  Future<void> _onSkipPreviousRequested(
    SkipPreviousRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is! PlayerActive) return;
    unawaited(AppHaptics.lightImpact());
    final current = state as PlayerActive;

    // Past 3 s, or on the first track, "previous" restarts the current one.
    if (_progress.value.position.inSeconds > 3 || !current.hasPrevious) {
      _isManualSeeking = true;
      try {
        _setPosition(Duration.zero);
        await _seek(SeekParams(position: Duration.zero));
      } finally {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        _isManualSeeking = false;
      }
    } else {
      // Up next stays next: the port moves it along when needed.
      await _skipPrevious();
    }
  }

  // ── Helpers de transition audio ──────────────────────────────────────────────

  Future<void> _onShuffleToggleRequested(
    ShuffleToggleRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is! PlayerActive) return;
    unawaited(AppHaptics.selectionClick());
    final current = state as PlayerActive;
    await _toggleShuffle(ToggleShuffleParams(enabled: !current.shuffleEnabled));
  }

  Future<void> _onRepeatModeChangeRequested(
    RepeatModeChangeRequested event,
    Emitter<PlayerState> emit,
  ) async {
    unawaited(AppHaptics.selectionClick());
    await _setRepeatMode(SetRepeatModeParams(mode: event.mode));
  }

  Future<void> _onVolumeChangeRequested(
    VolumeChangeRequested event,
    Emitter<PlayerState> emit,
  ) async {
    // Optimistic volume update in the UI
    if (state is PlayerActive) {
      emit((state as PlayerActive).copyWith(volume: event.volume));
    }
    await _setVolume(SetVolumeParams(volume: event.volume));
  }

  Future<void> _onSpeedChangeRequested(
    SpeedChangeRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is PlayerActive) {
      final next = (state as PlayerActive).copyWith(speed: event.speed);
      emit(next);
      _persistSession(next);
    }
    await _setSpeed(SetSpeedParams(speed: event.speed));
  }

  Future<void> _onPlayerDismissed(
    PlayerDismissed event,
    Emitter<PlayerState> emit,
  ) async {
    await _audioServicePort
        .stop(); // Actually stops the audio engine (e.g. swiped away while playing)
    await _clearPersistedSession();
    _sourceIds = null;
    _origin.value = null;
    emit(const PlayerIdle());
  }

  /// The place of the saved song in the restored queue, the songs gone
  /// left out: its saved place when it holds that song (a song queued
  /// twice, Play next on the one playing, comes back where it was), else
  /// its first place; null when it is gone.
  static int? _restoredIndexOf(
    PlaybackSessionSnapshot snapshot,
    Map<String, Track> kept,
  ) {
    final ids = snapshot.playbackTrackIds;
    final saved = snapshot.currentIndex;
    if (saved >= 0 &&
        saved < ids.length &&
        ids[saved] == snapshot.currentTrackId &&
        kept.containsKey(snapshot.currentTrackId)) {
      return ids.take(saved).where(kept.containsKey).length;
    }
    final first = [
      for (final id in ids)
        if (kept.containsKey(id)) id,
    ].indexOf(snapshot.currentTrackId);
    return first < 0 ? null : first;
  }

  Future<void> _onRestorePlaybackSessionRequested(
    RestorePlaybackSessionRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (state is! PlayerIdle) return;

    final snapshot = _sessionStore.load();
    if (snapshot == null) return;

    final wanted = {
      ...snapshot.originalTrackIds,
      ...snapshot.playbackTrackIds,
      snapshot.currentTrackId,
    }.toList(growable: false);
    final cachedTracks = (await _getTracksByIds(
      wanted,
    )).fold((_) => null, (tracks) => tracks);
    // A song played during the read (a file opened from another app on a
    // cold start) is the player's now: nothing of the session is loaded.
    if (state is! PlayerIdle) return;
    // A failed read is not a lost session: keep it for the next launch.
    if (cachedTracks == null) return;
    if (cachedTracks.isEmpty) {
      await _sessionStore.clear();
      return;
    }

    final trackById = {for (final track in cachedTracks) track.id: track};
    final originalTracks = snapshot.originalTrackIds
        .map((id) => trackById[id])
        .whereType<Track>()
        .toList(growable: false);
    final playbackTracks = <Track>[];
    final queuedByHand = <bool>[];
    final ids = snapshot.playbackTrackIds;
    for (var i = 0; i < ids.length; i++) {
      final track = trackById[ids[i]];
      if (track == null) continue;
      playbackTracks.add(track);
      queuedByHand.add(snapshot.upNextIndexes.contains(i));
    }

    // A song the library no longer shows (its file deleted, its folder
    // turned off) leaves the queue, the rest stays; without the song that
    // was playing, the saved place means nothing and the session goes.
    final currentIndex = _restoredIndexOf(snapshot, trackById);
    if (currentIndex == null) {
      await _clearPersistedSession();
      return;
    }
    final context = [
      for (var i = 0; i < playbackTracks.length; i++)
        if (!queuedByHand[i]) playbackTracks[i],
    ];
    final queue = Queue(
      originalTracks: List.unmodifiable(
        originalTracks.isEmpty ? context : originalTracks,
      ),
      playbackTracks: List.unmodifiable(playbackTracks),
      queuedByHand: List.unmodifiable(queuedByHand),
      currentIndex: currentIndex,
      shuffleEnabled: snapshot.shuffleEnabled,
      repeatMode: snapshot.repeatMode,
    );

    _restoringSnapshot = snapshot;
    // The order pages hand their songs in: a shuffled session still knows
    // its source.
    _sourceIds = [for (final t in queue.originalTracks) t.id];
    _origin.value = snapshot.origin;
    final loading = PlayerLoading(
      queue.currentTrack ?? playbackTracks[currentIndex],
    );
    emit(loading);

    final result = await _audioServicePort.restoreQueue(
      queue,
      position: Duration(milliseconds: snapshot.positionMs),
      play: event.play,
      volume: snapshot.volume,
      speed: snapshot.speed,
    );

    if (result.isLeft()) {
      if (identical(_restoringSnapshot, snapshot)) _restoringSnapshot = null;
      // A song played meanwhile interrupts the restore, which then fails:
      // that load is the player's now, not this one's to end.
      if (!identical(state, loading)) return;
      // Out of Loading: nothing else would ever end it.
      _sourceIds = null;
      _origin.value = null;
      emit(const PlayerIdle());
      await _clearPersistedSession();
    }
  }

  Future<void> _onQueueSetRequested(
    QueueSetRequested event,
    Emitter<PlayerState> emit,
  ) async {
    if (event.tracks.isEmpty) return;

    final upNext = _upNextToKeep();
    _sourceIds = [for (final t in event.tracks) t.id];
    _requestedTrackId = event.tracks[event.startIndex].id;
    emit(PlayerLoading(event.tracks[event.startIndex]));
    if (upNext.isNotEmpty) {
      await _loadKeepingUpNext(
        event.tracks,
        startIndex: event.startIndex,
        shuffle: _shuffleOf(asked: false),
        upNext: upNext,
      );
    } else {
      await _setQueue(
        SetQueueParams(
          tracks: event.tracks,
          startIndex: event.startIndex,
          shuffle: _shuffleOf(asked: false),
        ),
      );
    }
  }

  Future<void> _onQueueIndexRequested(
    QueueIndexRequested event,
    Emitter<PlayerState> emit,
  ) async {
    final current = state;
    if (current is! PlayerActive) return;
    // The port's queue: the state may not have taken in an edit yet.
    final queue = _audioServicePort.currentQueue ?? current.queue;
    if (event.index < 0 ||
        event.index >= queue.length ||
        event.index == queue.currentIndex) {
      return;
    }
    // A song queued by hand taken out meanwhile shifts the places: the
    // song tapped is not at its index any more.
    if (event.trackId case final id?
        when queue.playbackTracks[event.index].id != id) {
      return;
    }
    unawaited(AppHaptics.lightImpact());
    // No Loading state: _TrackChanged moves the active state to the new
    // index. The port keeps Up next right after the song jumped to.
    final result = await _skipToIndex(SkipToIndexParams(index: event.index));
    if (result.isLeft()) {
      emit(
        PlayerError(
          message: result.fold((f) => f.message, (_) => ''),
          lastTrack: current.currentTrack,
          lastQueue: queue,
        ),
      );
    }
  }

  /// The last removal, when it did not happen: its undo inserts nothing.
  /// Only the last removal can be undone, so one is enough. Compared by
  /// identity: two removals of the same slot are different edits.
  TrackRemovedFromQueue? _failedRemoval;

  /// Whether the port's queue (the one edits apply to, and up to date:
  /// edits run one at a time) still has [trackId] at [index], ahead of the
  /// song playing. The player may have reached the track while the edit
  /// was queued.
  bool _isAt(int index, String? trackId) {
    final queue = _audioServicePort.currentQueue;
    if (queue == null) return trackId == null;
    if (trackId == null) return true;
    final tracks = queue.playbackTracks;
    return index > queue.currentIndex &&
        index < tracks.length &&
        tracks[index].id == trackId;
  }

  Future<void> _onQueueEdit(
    QueueEditEvent event,
    Emitter<PlayerState> emit,
  ) async {
    switch (event) {
      case TrackAddedToQueue(:final undoing?)
          when identical(undoing, _failedRemoval):
        _failedRemoval = null;
        return;
      case TrackAddedToQueue(
        :final track,
        index: null,
        undoing: null,
        :final onQueued,
      ):
        final queue = await _queueToEdit();
        if (queue == null) {
          // Nothing loaded: a queue of one is the song playing.
          add(PlayTrackRequested(track));
          return;
        }
        final source = _sourceIds;
        // At the end of Up next, ahead of the rest of the context.
        final result = await _addToQueue(
          AddToQueueParams(track: track, index: queue.upNextEnd),
        );
        if (result.isRight()) _queued(source, 1, onQueued);
      case TrackAddedToQueue(
        :final track,
        :final index,
        :final byHand,
        :final undoing,
        :final onQueued,
      ):
        final source = _sourceIds;
        // Into its part as the queue stands now: a song queued by hand
        // anywhere else would be spent at once.
        final queue = _audioServicePort.currentQueue;
        final at = queue == null
            ? index
            : byHand
            ? (index ?? queue.upNextEnd).clamp(
                queue.upNextStart,
                queue.upNextEnd,
              )
            : (index ?? queue.length).clamp(queue.upNextEnd, queue.length);
        final result = await _addToQueue(
          AddToQueueParams(track: track, index: at, byHand: byHand),
        );
        // Putting back a song just removed queues nothing new.
        if (undoing == null && result.isRight()) {
          _queued(source, 1, onQueued);
        }
      case TrackRemovedFromQueue(:final index, :final trackId):
        _failedRemoval = event;
        if (!_isAt(index, trackId)) return;
        final result = await _removeFromQueue(
          RemoveFromQueueParams(index: index),
        );
        if (result.isRight()) _failedRemoval = null;
      case QueueItemMoved(:final oldIndex, :final newIndex, :final trackId):
        if (!_isAt(oldIndex, trackId)) return;
        // Within Up next or within the context: a song never changes layer.
        final queue = _audioServicePort.currentQueue;
        if (queue != null && queue.partOf(oldIndex) != queue.partOf(newIndex)) {
          return;
        }
        await _moveQueueItem(
          MoveQueueItemParams(oldIndex: oldIndex, newIndex: newIndex),
        );
      case TrackQueuedNext(:final track, :final onQueued):
        final queue = await _queueToEdit();
        if (queue == null) {
          add(PlayTrackRequested(track));
          return;
        }
        final source = _sourceIds;
        final result = await _addToQueue(
          AddToQueueParams(track: track, index: queue.currentIndex + 1),
        );
        if (result.isRight()) _queued(source, 1, onQueued);
      case TracksQueued(
        :final tracks,
        :final next,
        :final origin,
        :final onQueued,
      ):
        if (tracks.isEmpty) return;
        final queue = await _queueToEdit();
        if (queue == null) {
          add(
            PlayTrackRequested(
              tracks.first,
              contextQueue: tracks,
              contextIndex: 0,
              origin: origin,
            ),
          );
          return;
        }
        // One edit, all or none, at the place [queue] gives right now: a
        // skip or another queue cannot come between the songs.
        final source = _sourceIds;
        final result = await _addToQueue(
          AddToQueueParams.all(
            tracks,
            index: next ? queue.currentIndex + 1 : queue.upNextEnd,
          ),
        );
        if (result.isRight()) _queued(source, tracks.length, onQueued);
      case UpNextCleared():
        final queue = _audioServicePort.currentQueue;
        if (queue == null || queue.upNext.isEmpty) return;
        // One edit, all or none.
        await _audioServicePort.removeRangeFromQueue(
          queue.upNextStart,
          queue.upNextEnd,
        );
      case _SpentUpNextDropped():
        try {
          await _dropSpent();
        } finally {
          _droppingSpent = false;
        }
        // The player may have moved on again meanwhile.
        _scheduleSpentDrop();
    }
  }

  /// Takes the spent songs queued by hand out of the port's queue, last
  /// first, each checked again right before (an edit may have come
  /// between).
  Future<void> _dropSpent() async {
    while (true) {
      final queue = _audioServicePort.currentQueue;
      if (state is! PlayerActive || queue == null) return;
      final spent = queue.spentByHand;
      if (spent.isEmpty) return;
      final result = await _removeFromQueue(
        RemoveFromQueueParams(index: spent.last),
      );
      if (result.isLeft()) {
        _spentFailedOn = queue.currentTrack?.id;
        return;
      }
    }
  }

  /// Asks for the spent songs queued by hand to be taken out, once the
  /// player moved past them.
  void _scheduleSpentDrop() {
    if (_droppingSpent || isClosed) return;
    final queue = _audioServicePort.currentQueue;
    if (state is! PlayerActive || queue == null) return;
    if (queue.spentByHand.isEmpty) return;
    if (_spentFailedOn != null && _spentFailedOn == queue.currentTrack?.id) {
      return;
    }
    _spentFailedOn = null;
    _droppingSpent = true;
    _spentDropTimer = Timer(_spentDropDelay, () {
      if (isClosed) return;
      add(const _SpentUpNextDropped());
    });
  }

  /// Says that [count] songs were queued by hand, on the mini player and
  /// to the action ([onQueued]), unless the queue they went into was
  /// replaced while the player took them ([source] no longer the one): a
  /// queue started meanwhile holds none of them.
  void _queued(List<String>? source, int count, void Function()? onQueued) {
    if (!identical(_sourceIds, source)) return;
    _noticeQueued(count);
    onQueued?.call();
  }

  /// The queue Play next and Add to queue edit; null when nothing is
  /// loaded, and the songs play instead. Dismissing the player stops the
  /// engine but keeps its queue: a dead one, not edited. While a queue
  /// loads, the one to edit is the one coming (the engine still holds the
  /// last one while it fades out, or none at a cold start): wait for it,
  /// or for the load to end without one, rather than edit a queue about to
  /// go or play over a load (a play request is dropped while loading).
  Future<Queue?> _queueToEdit() async {
    if (state is PlayerIdle) return null;
    if (state is! PlayerLoading || _loaded(_audioServicePort.currentQueue)) {
      return _audioServicePort.currentQueue;
    }
    try {
      await Future.any<Object?>([
        _audioServicePort.queueStream.firstWhere(_loaded),
        stream.firstWhere((state) => state is! PlayerLoading),
      ]).timeout(const Duration(seconds: 30));
    } on Object {
      // Closed, or a load that never ends: what the port has.
    }
    // Past the delivery of that event (editing now would emit inside it),
    // and the queue as the port has it: the stream may replay an old one.
    await Future<void>.delayed(Duration.zero);
    if (state is PlayerIdle) return null;
    return _audioServicePort.currentQueue;
  }

  /// Whether [queue] is the one being loaded, not the one leaving.
  bool _loaded(Queue? queue) {
    if (queue == null) return false;
    final requested = _requestedTrackId;
    return requested == null || queue.currentTrack?.id == requested;
  }

  /// Tells the mini player [count] songs joined the queue, once they did.
  void _noticeQueued([int count = 1]) {
    if (!_noticesController.isClosed) {
      _noticesController.add(TrackQueued(count));
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // HANDLERS: incoming streams
  // ════════════════════════════════════════════════════════════════════════════

  /// Position ticks bypass the event queue entirely: no event, no emit.
  ///
  /// Ticks are only trusted while active: during loading they may still come
  /// from the outgoing source, and [_onStatusChanged] seeds the position from
  /// the engine snapshot when the new track becomes active.
  void _onPositionTick(Duration position) {
    if (isClosed || _isManualSeeking) return;
    final current = state;
    if (current is! PlayerActive) return;
    _setPosition(position);
    // Ticks can overtake a queued _TrackChanged: never persist the new
    // track's position under the previous track's id.
    if (_audioServicePort.currentTrack?.id != current.currentTrack.id) return;
    _persistPositionIfNeeded(current);
  }

  void _setPosition(Duration position) =>
      _progress.value = _progress.value.copyWith(position: position);

  void _onDurationUpdated(_DurationUpdated event, Emitter<PlayerState> emit) {
    if (state is PlayerActive) {
      final current = state as PlayerActive;
      final fallbackDuration = Duration(
        milliseconds: current.currentTrack.durationMs,
      );
      final next = current.copyWith(
        duration: event.duration == Duration.zero
            ? fallbackDuration
            : event.duration,
      );
      emit(next);
      _persistSession(next);
    }
  }

  void _onStatusChanged(_StatusChanged event, Emitter<PlayerState> emit) {
    switch (state) {
      case PlayerLoading(:final track):
        if (event.status == PlaybackStatus.playing ||
            event.status == PlaybackStatus.paused) {
          var queue = _audioServicePort.currentQueue ?? Queue.single(track);
          // Only realign when the queue names another track: looking the
          // loaded track up by id would pick the first copy of a track
          // queued more than once.
          if (queue.currentTrack?.id != track.id) {
            final loadedIndex = queue.playbackTracks.indexWhere(
              (t) => t.id == track.id,
            );
            if (loadedIndex >= 0) {
              queue = queue.copyWith(currentIndex: loadedIndex);
            }
          }
          final restored = _restoringSnapshot;
          final targetVolume = restored?.volume ?? 1.0;

          _setPosition(_audioServicePort.currentPosition);
          final next = PlayerActive(
            currentTrack: track,
            status: event.status,
            duration: _audioServicePort.currentDuration == Duration.zero
                ? Duration(milliseconds: track.durationMs)
                : _audioServicePort.currentDuration,
            queue: queue,
            shuffleEnabled: queue.shuffleEnabled,
            repeatMode: queue.repeatMode,
            volume: targetVolume,
            speed: restored?.speed ?? 1.0,
          );

          emit(next);

          _persistSession(next);
          _restoringSnapshot = null;
          _scheduleSpentDrop();
        }
      case PlayerActive():
        final current = state as PlayerActive;
        final next = current.copyWith(status: event.status);

        if (_shouldClearSessionAfterStop(next)) {
          // Instead of Idle (clearing player), we stay Active but reset position to 0
          // and ensure the status is "paused" for the UI.
          final resetState = next.copyWith(status: PlaybackStatus.paused);
          _setPosition(Duration.zero);
          emit(resetState);
          _persistSession(resetState);

          // Explicitly sync the audio engine to position 0
          unawaited(_audioServicePort.seekTo(Duration.zero));
        } else {
          emit(next);
          _persistSession(next);
        }
      case _:
        break;
    }
  }

  void _onTrackChanged(_TrackChanged event, Emitter<PlayerState> emit) {
    if (event.track == null) return;
    switch (state) {
      case PlayerLoading():
        final requested = _requestedTrackId;
        if (requested != null && event.track!.id != requested) return;
        emit(PlayerLoading(event.track!));
      case PlayerActive():
        final current = state as PlayerActive;
        // The port's queue says which entry plays. Looking the track up by
        // id would pick the first copy of a track queued more than once.
        // Track and queue are read together: the event may be a step behind.
        final queue = _audioServicePort.currentQueue ?? current.queue;
        final track = queue.currentTrack ?? event.track!;
        if (track.id != current.currentTrack.id) {
          _setPosition(Duration.zero);
        }
        final next = current.copyWith(
          currentTrack: track,
          duration: Duration(milliseconds: track.durationMs),
          queue: queue,
        );
        emit(next);
        _persistSession(next);
        _scheduleSpentDrop();
      case _:
        break;
    }
  }

  void _onQueueChanged(_QueueChanged event, Emitter<PlayerState> emit) {
    if (state is PlayerActive) {
      final current = state as PlayerActive;
      final next = current.copyWith(
        queue: event.queue,
        shuffleEnabled: event.queue.shuffleEnabled,
        repeatMode: event.queue.repeatMode,
      );
      emit(next);
      _persistSession(next);
      _scheduleSpentDrop();
    }
  }

  void _onVolumeUpdated(_VolumeUpdated event, Emitter<PlayerState> emit) {
    if (state is PlayerActive) {
      final next = (state as PlayerActive).copyWith(volume: event.volume);
      emit(next);
      _persistSession(next);
    }
  }

  void _onAudioError(_AudioErrorOccurred event, Emitter<PlayerState> emit) {
    // The raw engine message is for the log; the user gets the song title.
    appLogger.w('[PlayerBloc] audio error: ${event.message}');
    if (!_noticesController.isClosed) {
      _noticesController.add(
        TrackUnplayable(_audioServicePort.currentTrack?.title),
      );
    }
    // just_audio's maxSkipsOnError handles recovery: no timer, no state replace.
  }

  void _persistPositionIfNeeded(PlayerActive state) {
    final bucket = _progress.value.position.inSeconds ~/ 5;
    if (_lastPersistedPositionSecond == bucket) return;
    _lastPersistedPositionSecond = bucket;
    _persistSession(state);
  }

  bool _shouldClearSessionAfterStop(PlayerActive state) {
    // ProcessingState.completed (mapped to stopped) in just_audio signifies
    // the end of the entire playlist when repetition is off.
    if (state.status != PlaybackStatus.stopped) return false;
    if (state.queue.repeatMode != RepeatMode.off) return false;

    // We assume that if it's completed, it's the end, regardless of sub-second
    // precision issues with the last reported position.
    return true;
  }

  void _persistSession(PlayerActive state) {
    final maxDuration = state.duration.inMilliseconds == 0
        ? state.currentTrack.durationMs
        : state.duration.inMilliseconds;
    final positionMs = _progress.value.position.inMilliseconds.clamp(
      0,
      maxDuration,
    );
    unawaited(
      _sessionStore.save(
        PlaybackSessionSnapshot(
          currentTrackId: state.currentTrack.id,
          originalTrackIds: state.queue.originalTracks
              .map((t) => t.id)
              .toList(growable: false),
          playbackTrackIds: state.queue.playbackTracks
              .map((t) => t.id)
              .toList(growable: false),
          upNextIndexes: [
            for (var i = 0; i < state.queue.length; i++)
              if (state.queue.queuedByHand[i]) i,
          ],
          currentIndex: state.queue.currentIndex,
          positionMs: positionMs,
          wasPlaying: state.isPlaying,
          shuffleEnabled: state.queue.shuffleEnabled,
          repeatMode: state.queue.repeatMode,
          volume: state.volume,
          speed: state.speed,
          origin: _origin.value,
        ),
      ),
    );
  }

  Future<void> _clearPersistedSession() async {
    _lastPersistedPositionSecond = null;
    _restoringSnapshot = null;
    await _sessionStore.clear();
  }

  // ════════════════════════════════════════════════════════════════════════════
  // LIFECYCLE
  // ════════════════════════════════════════════════════════════════════════════

  /// Keeps the progress clock aligned with the structural state, and drops
  /// the pending track request once loading is over (success or failure).
  @override
  void onChange(Change<PlayerState> change) {
    super.onChange(change);
    if (change.nextState is! PlayerLoading) _requestedTrackId = null;
    _progress.value = switch (change.nextState) {
      PlayerActive(:final duration) => _progress.value.copyWith(
        duration: duration,
      ),
      PlayerLoading(:final track) => PlaybackProgress.zero.copyWith(
        duration: Duration(milliseconds: track.durationMs),
      ),
      PlayerIdle() => PlaybackProgress.zero,
      PlayerError() => _progress.value,
    };
  }

  @override
  Future<void> close() async {
    _spentDropTimer?.cancel();
    await Future.wait([
      _positionSub.cancel(),
      _bufferedSub.cancel(),
      _durationSub.cancel(),
      _statusSub.cancel(),
      _trackSub.cancel(),
      _queueSub.cancel(),
      _volumeSub.cancel(),
      _errorSub.cancel(),
    ]);
    await _noticesController.close();
    // Events queued before close can still emit (and hit onChange) while
    // super.close() drains them, so the notifier must outlive it.
    await super.close();
    _progress.dispose();
    _origin.dispose();
  }
}
