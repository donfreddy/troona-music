import 'dart:async';

import 'package:troona/core/error/error_handler.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/ports/audio_service_port.dart';

/// Analyses the songs about to play, one at a time, as the queue moves, and
/// keeps what it found for the player, which reads it at once ([known])
/// rather than wait: analysing a song takes seconds.
///
/// Only while [wanted]; the songs [targetsOf] names, in its order, the
/// song playing first. Never the whole library: a song is analysed once,
/// when it is about to play.
base class QueueAnalysisPrefetcher<T extends Object> {
  QueueAnalysisPrefetcher({
    required AudioServicePort port,
    required Future<T?> Function(Track track) analyze,
    required bool Function() wanted,
    Iterable<Track> Function(Queue queue)? targetsOf,
    int kept = 64,
    DateTime Function()? now,
  }) : _port = port,
       _analyze = analyze,
       _wanted = wanted,
       _targetsOf = targetsOf ?? playingAndNext,
       _kept = kept,
       _now = now ?? DateTime.now;

  final AudioServicePort _port;
  final Future<T?> Function(Track track) _analyze;
  final bool Function() _wanted;
  final Iterable<Track> Function(Queue queue) _targetsOf;
  final DateTime Function() _now;

  /// How many songs' results are kept, the last found.
  final int _kept;

  /// A song whose analysis found nothing is not asked again before this:
  /// the queue is published again on every play and pause, and a failure
  /// that may pass (a timeout, the channel not there yet) would decode
  /// the file each time. A file that cannot be read is remembered by the
  /// repository for good.
  static const retryAfter = Duration(minutes: 10);

  /// The song playing, then the next.
  static Iterable<Track> playingAndNext(Queue queue) => [
    ?queue.currentTrack,
    ?queue.nextTrack,
  ];

  /// Results found, by song id, the oldest first (a map literal keeps its
  /// order).
  final _found = <String, T>{};

  /// Songs to analyse, in order; replaced on each change of the queue.
  final _pending = <Track>[];

  /// When each song whose analysis found nothing was last asked.
  final _missed = <String, DateTime>{};
  bool _running = false;
  StreamSubscription<Queue>? _queue;

  void start() => _queue ??= _port.queueStream.listen(_onQueue);

  Future<void> stop() async {
    await _queue?.cancel();
    _queue = null;
    _pending.clear();
  }

  /// What was found for [track]; null when nothing is known yet.
  T? known(Track track) => _found[track.id];

  void _onQueue(Queue queue) {
    _pending.clear();
    if (!_wanted()) return;
    for (final track in _targetsOf(queue)) {
      if (!_due(track.id)) continue;
      if (_pending.any((t) => t.id == track.id)) continue;
      _pending.add(track);
    }
    unawaited(_drain());
  }

  Future<void> _drain() async {
    if (_running) return;
    _running = true;
    try {
      while (_pending.isNotEmpty) {
        final track = _pending.removeAt(0);
        if (!_due(track.id) || !_wanted()) continue;
        T? result;
        try {
          result = await _analyze(track);
        } catch (e, st) {
          ErrorHandler.handle(e, st);
        }
        if (result != null) {
          _missed.remove(track.id);
          _remember(track.id, result);
        } else {
          final now = _now();
          _missed
            ..removeWhere((_, at) => now.difference(at) >= retryAfter)
            ..[track.id] = now;
        }
      }
    } finally {
      _running = false;
    }
  }

  /// Whether [id] is worth asking: not known, and not missed within
  /// [retryAfter]. Checked again once the song before is done, so a song
  /// queued again during its own analysis is skipped then.
  bool _due(String id) {
    if (_found.containsKey(id)) return false;
    final missed = _missed[id];
    return missed == null || _now().difference(missed) >= retryAfter;
  }

  void _remember(String id, T result) {
    _found
      ..remove(id)
      ..[id] = result;
    while (_found.length > _kept) {
      _found.remove(_found.keys.first);
    }
  }
}
