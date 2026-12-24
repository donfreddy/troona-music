import 'dart:math' as math show max, min;
import 'dart:math' show Random;

import 'package:flutter/foundation.dart'; // @immutable, listEquals

import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/repeat_mode.dart';

/// Immutable representation of the playback queue.
///
/// Two layers in one list. The **context** is the album, playlist or songs
/// the queue was started from: [originalTracks] in their own order, played
/// in that order or shuffled. **Up next** are the songs queued by hand
/// (Play next, Add to queue): they play right after the current song,
/// before the rest of the context, and leave once played. Shuffle and
/// repeat apply to the context only.
///
/// [playbackTracks] is the one list the engine plays, the two layers laid
/// out: the context up to its current song, then Up next, then the rest of
/// the context. [queuedByHand] marks the Up next songs in it, entry by
/// entry (a song may be in both layers). A song queued by hand stays in
/// the list while it plays; once the player moves on, it is spent
/// ([spentByHand]) and the player takes it out.
///
/// All mutation methods return a new [Queue] instance: the original is never
/// modified.
@immutable
class Queue {
  /// The context in its own order (album, playlist, …), without the songs
  /// queued by hand.
  final List<Track> originalTracks;

  /// Tracks in playback order, the engine's list: the context (in its own
  /// order, or shuffled) with Up next laid out after its current song.
  final List<Track> playbackTracks;

  /// Whether each entry of [playbackTracks] was queued by hand.
  final List<bool> queuedByHand;

  final int currentIndex;
  final bool shuffleEnabled;
  final RepeatMode repeatMode;

  /// [queuedByHand] defaults to none: every entry is the context.
  Queue({
    required this.originalTracks,
    required this.playbackTracks,
    List<bool>? queuedByHand,
    required this.currentIndex,
    required this.shuffleEnabled,
    required this.repeatMode,
  }) : assert(
         queuedByHand == null || queuedByHand.length == playbackTracks.length,
       ),
       queuedByHand =
           queuedByHand ??
           List.unmodifiable(List.filled(playbackTracks.length, false));

  // ---------------------------------------------------------------------------
  // Factory constructors
  // ---------------------------------------------------------------------------

  /// Creates a single-track queue with all defaults.
  factory Queue.single(Track track) => Queue(
    originalTracks: List.unmodifiable([track]),
    playbackTracks: List.unmodifiable([track]),
    currentIndex: 0,
    shuffleEnabled: false,
    repeatMode: RepeatMode.off,
  );

  /// Creates a queue from [tracks], optionally starting at [startIndex] and
  /// with shuffle / repeat pre-configured. [upNext] are songs queued by
  /// hand, laid out right after the start track.
  factory Queue.fromTracks(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffleEnabled = false,
    RepeatMode repeatMode = RepeatMode.off,
    List<Track> upNext = const [],
  }) {
    final playback = shuffleEnabled
        ? _buildShuffled(tracks, startIndex)
        : List<Track>.from(tracks);
    final current = shuffleEnabled ? 0 : startIndex;
    playback.insertAll(current + 1, upNext);

    return Queue(
      originalTracks: List.unmodifiable(tracks),
      playbackTracks: List.unmodifiable(playback),
      queuedByHand: List.unmodifiable([
        for (var i = 0; i < playback.length; i++)
          i > current && i <= current + upNext.length,
      ]),
      currentIndex: current,
      shuffleEnabled: shuffleEnabled,
      repeatMode: repeatMode,
    );
  }

  // ---------------------------------------------------------------------------
  // Derived accessors
  // ---------------------------------------------------------------------------

  /// The track currently loaded in the player, or null if the queue is empty.
  Track? get currentTrack =>
      currentIndex >= 0 && currentIndex < playbackTracks.length
      ? playbackTracks[currentIndex]
      : null;

  /// The next track to play, respecting [repeatMode].
  Track? get nextTrack {
    if (playbackTracks.isEmpty) return null;
    if (repeatMode == RepeatMode.one) return currentTrack;
    if (currentIndex < playbackTracks.length - 1) {
      return playbackTracks[currentIndex + 1];
    }
    if (repeatMode == RepeatMode.all) return playbackTracks.first;
    return null;
  }

  /// The previous track, respecting [repeatMode].
  Track? get previousTrack {
    final index = previousIndex;
    return index == null ? null : playbackTracks[index];
  }

  /// Where the previous track is, respecting [repeatMode]: from the first
  /// song queued by hand, the last song of the context played. Spent songs
  /// queued by hand ([spentByHand]) are passed over: once played, they
  /// left, even before the player takes them out.
  int? get previousIndex {
    if (playbackTracks.isEmpty) return null;
    if (repeatMode == RepeatMode.one) return currentIndex;
    final spent = spentByHand.toSet();
    var i = currentIndex - 1;
    while (i >= 0 && spent.contains(i)) {
      i--;
    }
    if (i >= 0) return i;
    if (repeatMode != RepeatMode.all) return null;
    i = playbackTracks.length - 1;
    while (i > currentIndex && spent.contains(i)) {
      i--;
    }
    return i;
  }

  /// Whether there is a track after the current one.
  bool get hasNext => nextTrack != null;

  /// Whether there is a track before the current one.
  bool get hasPrevious => previousTrack != null;

  int get length => playbackTracks.length;

  bool get isEmpty => playbackTracks.isEmpty;

  /// Where Up next starts: right after the current song.
  int get upNextStart => currentIndex + 1;

  /// Where Up next ends (exclusive), and the rest of the context starts:
  /// past the songs queued by hand that follow the current one.
  int get upNextEnd {
    var i = upNextStart;
    while (i < playbackTracks.length && queuedByHand[i]) {
      i++;
    }
    return i;
  }

  /// The songs queued by hand still to play, in their order.
  List<Track> get upNext => isEmpty
      ? const []
      : List.unmodifiable(playbackTracks.sublist(upNextStart, upNextEnd));

  /// Whether the song playing was queued by hand.
  bool get playingByHand => !isEmpty && queuedByHand[currentIndex];

  /// Entries queued by hand that are neither playing nor in Up next: played
  /// or skipped, for the player to take out. Ascending.
  List<int> get spentByHand {
    final start = upNextStart, end = upNextEnd;
    return [
      for (var i = 0; i < playbackTracks.length; i++)
        if (queuedByHand[i] && i != currentIndex && (i < start || i >= end)) i,
    ];
  }

  /// This queue without its spent entries ([spentByHand]).
  Queue withoutSpent() {
    var queue = this;
    for (final index in spentByHand.reversed) {
      queue = queue.removeAt(index);
    }
    return queue;
  }

  /// The queue once [index] plays, Up next still right after it.
  ///
  /// Jumping to a song of Up next skips the ones before it. Into the
  /// context, Up next stays whole and moves after the song jumped to; the
  /// song playing, if queued by hand, goes with it when the jump is
  /// backwards (it was left, not heard), and is spent forwards. Spent
  /// entries are left out.
  Queue playingAt(int index) {
    if (index < 0 || index >= playbackTracks.length) return this;
    if (index == currentIndex) return withoutSpent();
    final start = upNextStart, end = upNextEnd;
    final byHand = queuedByHand[index];
    // A spent entry: no layout of its own.
    if (byHand && (index < start || index >= end)) {
      return copyWith(currentIndex: index).withoutSpent();
    }

    final context = [
      for (var i = 0; i < playbackTracks.length; i++)
        if (!queuedByHand[i]) i,
    ];
    final List<int> kept;
    final int at; // how many context entries come before what is kept
    if (byHand) {
      kept = [for (var i = index; i < end; i++) i];
      at = context.where((i) => i < start).length;
    } else {
      kept = [
        if (index < currentIndex && playingByHand) currentIndex,
        for (var i = start; i < end; i++) i,
      ];
      at = context.indexOf(index) + 1;
    }
    final order = [...context.take(at), ...kept, ...context.skip(at)];
    return copyWith(
      playbackTracks: List.unmodifiable([
        for (final i in order) playbackTracks[i],
      ]),
      queuedByHand: List.unmodifiable([for (final i in order) queuedByHand[i]]),
      currentIndex: byHand ? at : at - 1,
    );
  }

  /// Whether moving the player to [index] as it is, without changing the
  /// order, lays the queue out as [playingAt] does (once the spent entries
  /// are out): when not, the order must change first.
  bool keepsLayoutAt(int index) {
    final moved = copyWith(currentIndex: index).withoutSpent();
    final laidOut = playingAt(index);
    return moved.currentIndex == laidOut.currentIndex &&
        listEquals(moved.playbackTracks, laidOut.playbackTracks) &&
        listEquals(moved.queuedByHand, laidOut.queuedByHand);
  }

  /// Which part of the queue [index] is in: what is ahead is either Up next
  /// or the rest of the context; null for the history and the song playing.
  QueuePart? partOf(int index) {
    if (index <= currentIndex || index >= playbackTracks.length) return null;
    return index < upNextEnd ? QueuePart.upNext : QueuePart.context;
  }

  /// The context entry the queue is at: the song playing, else the last
  /// song of the context before it; -1 when none.
  int get _contextAnchor {
    for (var i = currentIndex; i >= 0 && i < playbackTracks.length; i--) {
      if (!queuedByHand[i]) return i;
    }
    return -1;
  }

  /// How many context entries come before [index].
  int _contextCountBefore(int index) {
    var count = 0;
    for (var i = 0; i < index && i < playbackTracks.length; i++) {
      if (!queuedByHand[i]) count++;
    }
    return count;
  }

  // ---------------------------------------------------------------------------
  // Mutation helpers: all return new Queue instances
  // ---------------------------------------------------------------------------

  /// Advances to the next track.
  ///
  /// Returns null when the queue is exhausted and [repeatMode] is [RepeatMode.off].
  Queue? skipToNext() {
    if (playbackTracks.isEmpty) return null;
    if (repeatMode == RepeatMode.one) return this;

    if (currentIndex < playbackTracks.length - 1) {
      return copyWith(currentIndex: currentIndex + 1);
    }
    if (repeatMode == RepeatMode.all) return copyWith(currentIndex: 0);
    return null; // end of queue with no repeat
  }

  /// Steps back to the previous track.
  Queue skipToPrevious() {
    if (playbackTracks.isEmpty) return this;
    if (repeatMode == RepeatMode.one) return this;

    if (currentIndex > 0) return copyWith(currentIndex: currentIndex - 1);
    if (repeatMode == RepeatMode.all) {
      return copyWith(currentIndex: playbackTracks.length - 1);
    }
    return copyWith(currentIndex: 0);
  }

  /// Jumps directly to [index] in [playbackTracks], the order as it is.
  Queue jumpTo(int index) {
    assert(index >= 0 && index < playbackTracks.length);
    return copyWith(currentIndex: index);
  }

  /// Toggles shuffle on/off for the context, preserving the current track.
  ///
  /// Up next stays right after the current song; spent entries are left
  /// out. Shuffled, the context's current song comes first.
  Queue toggleShuffle() {
    if (playbackTracks.isEmpty) {
      return copyWith(shuffleEnabled: !shuffleEnabled);
    }
    final anchor = _contextAnchor;
    final anchorTrack = anchor >= 0 ? playbackTracks[anchor] : null;
    final byHand = playingByHand;
    final ahead = [if (byHand) currentTrack!, ...upNext];
    final inOriginal = anchorTrack == null
        ? -1
        : originalTracks.indexOf(anchorTrack);

    final List<Track> context;
    final int at; // place of the anchor in the new context order
    if (shuffleEnabled) {
      context = originalTracks;
      at = inOriginal;
    } else if (inOriginal < 0) {
      context = originalTracks.isEmpty
          ? const []
          : _buildShuffled(
              originalTracks,
              Random().nextInt(originalTracks.length),
            );
      at = -1;
    } else {
      context = _buildShuffled(originalTracks, inOriginal);
      at = 0;
    }

    final playback = [
      ...context.take(at + 1),
      ...ahead,
      ...context.skip(at + 1),
    ];
    return copyWith(
      playbackTracks: List.unmodifiable(playback),
      queuedByHand: List.unmodifiable([
        for (var i = 0; i < playback.length; i++)
          i > at && i <= at + ahead.length,
      ]),
      currentIndex: byHand
          ? at + 1
          : at.clamp(0, math.max(0, playback.length - 1)),
      shuffleEnabled: !shuffleEnabled,
    );
  }

  /// Returns a new queue with [mode] applied.
  Queue setRepeatMode(RepeatMode mode) => copyWith(repeatMode: mode);

  /// Returns a new queue with [track] appended; see [insertAllAt].
  Queue addTrack(Track track, {bool byHand = false}) =>
      insertAllAt(playbackTracks.length, [track], byHand: byHand);

  /// Returns a new queue with [track] inserted at playback [index]; see
  /// [insertAllAt].
  Queue insertAt(int index, Track track, {bool byHand = false}) =>
      insertAllAt(index, [track], byHand: byHand);

  /// Returns a new queue with [tracks] inserted at playback [index], in
  /// their order: queued by hand when [byHand], else into the context.
  ///
  /// Into the context without shuffle, the original order gets the same
  /// slot; shuffled, they are appended to it. [currentIndex] keeps pointing
  /// at the same track.
  Queue insertAllAt(int index, List<Track> tracks, {bool byHand = false}) {
    if (tracks.isEmpty) return this;
    final at = index.clamp(0, playbackTracks.length);
    final newPlayback = List<Track>.from(playbackTracks)..insertAll(at, tracks);
    final newFlags = List<bool>.from(queuedByHand)
      ..insertAll(at, List.filled(tracks.length, byHand));
    List<Track>? newOriginal;
    if (!byHand) {
      newOriginal = List<Track>.from(originalTracks);
      final slot = _contextCountBefore(at);
      if (!shuffleEnabled && slot <= newOriginal.length) {
        newOriginal.insertAll(slot, tracks);
      } else {
        newOriginal.addAll(tracks);
      }
    }
    return copyWith(
      originalTracks: newOriginal == null
          ? null
          : List.unmodifiable(newOriginal),
      playbackTracks: List.unmodifiable(newPlayback),
      queuedByHand: List.unmodifiable(newFlags),
      currentIndex: at <= currentIndex && playbackTracks.isNotEmpty
          ? currentIndex + tracks.length
          : currentIndex,
    );
  }

  /// Returns a new queue with the track at [index] removed.
  ///
  /// [currentIndex] is adjusted so it keeps pointing at the same track.
  Queue removeAt(int index) {
    if (index < 0 || index >= playbackTracks.length) return this;
    final removed = playbackTracks[index];
    final newPlayback = List<Track>.from(playbackTracks)..removeAt(index);
    final newFlags = List<bool>.from(queuedByHand)..removeAt(index);
    List<Track>? newOriginal;
    if (!queuedByHand[index]) {
      newOriginal = List<Track>.from(originalTracks);
      final slot = _contextCountBefore(index);
      if (!shuffleEnabled &&
          slot < newOriginal.length &&
          newOriginal[slot].id == removed.id) {
        // Same order as playback: drop the very same slot.
        newOriginal.removeAt(slot);
      } else {
        // Shuffled: drop a single occurrence, the track may be queued twice.
        final original = newOriginal.indexWhere((t) => t.id == removed.id);
        if (original != -1) newOriginal.removeAt(original);
      }
    }

    var newIndex = currentIndex;
    if (index < currentIndex) newIndex--;
    if (newPlayback.isEmpty) {
      newIndex = 0;
    } else {
      newIndex = newIndex.clamp(0, newPlayback.length - 1);
    }

    return copyWith(
      originalTracks: newOriginal == null
          ? null
          : List.unmodifiable(newOriginal),
      playbackTracks: List.unmodifiable(newPlayback),
      queuedByHand: List.unmodifiable(newFlags),
      currentIndex: newIndex,
    );
  }

  /// Returns a new queue without the tracks from [start] to [end]
  /// (exclusive); see [removeAt].
  Queue removeRange(int start, int end) {
    var queue = this;
    for (var i = math.min(end, playbackTracks.length) - 1; i >= start; i--) {
      queue = queue.removeAt(i);
    }
    return queue;
  }

  /// Returns a new queue with the item at [oldIndex] moved to [newIndex].
  /// The entry stays in its layer.
  ///
  /// Without shuffle the move is also the new original order, so it survives
  /// toggling shuffle on and off.
  Queue moveItem(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return this;
    final newPlayback = List<Track>.from(playbackTracks);
    final item = newPlayback.removeAt(oldIndex);
    newPlayback.insert(newIndex, item);
    final newFlags = List<bool>.from(queuedByHand);
    final flag = newFlags.removeAt(oldIndex);
    newFlags.insert(newIndex, flag);

    var newCurrent = currentIndex;
    if (oldIndex == currentIndex) {
      newCurrent = newIndex;
    } else if (oldIndex < currentIndex && newIndex >= currentIndex) {
      newCurrent--;
    } else if (oldIndex > currentIndex && newIndex <= currentIndex) {
      newCurrent++;
    }

    return copyWith(
      originalTracks: shuffleEnabled || flag
          ? null
          : List.unmodifiable([
              for (var i = 0; i < newPlayback.length; i++)
                if (!newFlags[i]) newPlayback[i],
            ]),
      playbackTracks: List.unmodifiable(newPlayback),
      queuedByHand: List.unmodifiable(newFlags),
      currentIndex: newCurrent,
    );
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Fisher-Yates shuffle that places the track at [startIndex] first.
  static List<Track> _buildShuffled(List<Track> tracks, int startIndex) {
    final list = List<Track>.from(tracks);
    final first = list.removeAt(startIndex);
    final rng = Random();
    for (int i = list.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
    return [first, ...list];
  }

  // ---------------------------------------------------------------------------
  // copyWith
  // ---------------------------------------------------------------------------

  /// A new [playbackTracks] needs its [queuedByHand].
  Queue copyWith({
    List<Track>? originalTracks,
    List<Track>? playbackTracks,
    List<bool>? queuedByHand,
    int? currentIndex,
    bool? shuffleEnabled,
    RepeatMode? repeatMode,
  }) {
    assert(playbackTracks == null || queuedByHand != null);
    return Queue(
      originalTracks: originalTracks ?? this.originalTracks,
      playbackTracks: playbackTracks ?? this.playbackTracks,
      queuedByHand: queuedByHand ?? this.queuedByHand,
      currentIndex: currentIndex ?? this.currentIndex,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
    );
  }

  // ---------------------------------------------------------------------------
  // Equality
  // ---------------------------------------------------------------------------

  /// Two queues are equal when they have the same [currentIndex],
  /// [shuffleEnabled], [repeatMode], and **identical** track lists and
  /// layers, element by element.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Queue &&
          currentIndex == other.currentIndex &&
          shuffleEnabled == other.shuffleEnabled &&
          repeatMode == other.repeatMode &&
          listEquals(originalTracks, other.originalTracks) &&
          listEquals(playbackTracks, other.playbackTracks) &&
          listEquals(queuedByHand, other.queuedByHand);

  @override
  int get hashCode => Object.hash(
    currentIndex,
    shuffleEnabled,
    repeatMode,
    Object.hashAll(originalTracks),
    Object.hashAll(playbackTracks),
    Object.hashAll(queuedByHand),
  );
}

/// The two parts of what is ahead in a [Queue].
enum QueuePart {
  /// Songs queued by hand.
  upNext,

  /// The rest of the album, playlist or songs the queue was started from.
  context,
}
