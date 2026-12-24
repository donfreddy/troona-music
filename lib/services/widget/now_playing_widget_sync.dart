import 'dart:async';

import 'package:troona/features/player/domain/entities/playback_state.dart';
import 'package:troona/features/player/presentation/bloc/player/player_bloc.dart';
import 'package:troona/services/widget/now_playing_widget_port.dart';

/// Keeps the home screen widget on the song loaded.
///
/// It reads the player's states, not the port's: only the player tells a
/// song paused from a player dismissed (the engine keeps its dead queue).
/// Only a song playing is drawn so, as the system's media session says: the
/// widget's button toggles from that, so a song loading or buffering shows
/// Play, and a session restored paused never flashes Pause. Nothing is sent
/// until the player has had a song in this process: a cold start begins
/// idle, before its session is restored, and must not wipe the last song
/// the widget shows (its Play resumes that session). Only what the widget
/// shows changing is sent: the player emits for its volume and speed too.
final class NowPlayingWidgetSync {
  final NowPlayingWidgetPort _widget;
  final Stream<PlayerState> _states;
  final PlayerState _initial;

  StreamSubscription<PlayerState>? _sub;
  var _hadSong = false;
  NowPlayingWidgetData? _sent;

  NowPlayingWidgetSync({
    required NowPlayingWidgetPort widget,
    required Stream<PlayerState> states,
    required PlayerState initial,
  }) : _widget = widget,
       _states = states,
       _initial = initial;

  void start() {
    _sub ??= _states.listen(_onState);
    _onState(_initial);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
  }

  void _onState(PlayerState state) {
    final data = dataOf(state);
    if (data == null && !_hadSong) return;
    if (data != null) _hadSong = true;
    if (data == _sent) return;
    _sent = data;
    unawaited(_widget.publish(data));
  }

  /// What the widget shows for [state]; null for nothing loaded.
  static NowPlayingWidgetData? dataOf(PlayerState state) {
    final (track, playing) = switch (state) {
      PlayerActive(:final currentTrack, :final status) => (
        currentTrack,
        status == PlaybackStatus.playing,
      ),
      PlayerLoading(:final track) => (track, false),
      PlayerError(:final lastTrack) => (lastTrack, false),
      PlayerIdle() => (null, false),
    };
    if (track == null) return null;
    return NowPlayingWidgetData(
      title: track.title,
      artist: track.artist,
      artworkPath: track.artworkPath,
      playing: playing,
    );
  }
}
