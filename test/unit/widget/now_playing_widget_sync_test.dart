import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/domain/entities/playback_state.dart';
import 'package:troona/features/player/domain/entities/queue.dart';
import 'package:troona/features/player/domain/entities/repeat_mode.dart';
import 'package:troona/features/player/presentation/bloc/player/player_bloc.dart';
import 'package:troona/services/widget/now_playing_widget_port.dart';
import 'package:troona/services/widget/now_playing_widget_sync.dart';

import '../../helpers/fake_player.dart';

final class _FakeWidget implements NowPlayingWidgetPort {
  final sent = <NowPlayingWidgetData?>[];

  @override
  Future<void> publish(NowPlayingWidgetData? data) async => sent.add(data);
}

PlayerActive _active(
  Track track, {
  PlaybackStatus status = PlaybackStatus.playing,
  double volume = 1,
}) => PlayerActive(
  currentTrack: track,
  status: status,
  duration: const Duration(minutes: 1),
  queue: Queue.fromTracks([track]),
  shuffleEnabled: false,
  repeatMode: RepeatMode.off,
  volume: volume,
);

void main() {
  final a = testTrack('a', durationMs: 60000)..artworkPath = '/covers/a.jpg';
  final b = testTrack('b', durationMs: 60000, artist: '');

  late _FakeWidget widget;
  late StreamController<PlayerState> states;
  late NowPlayingWidgetSync sync;

  void start(PlayerState initial) {
    widget = _FakeWidget();
    states = StreamController<PlayerState>();
    sync = NowPlayingWidgetSync(
      widget: widget,
      states: states.stream,
      initial: initial,
    )..start();
  }

  tearDown(() async {
    await sync.dispose();
    await states.close();
  });

  test('a song playing is sent with its cover', () async {
    start(_active(a));
    expect(widget.sent, [
      const NowPlayingWidgetData(
        title: 'Title a',
        artist: 'Artist',
        artworkPath: '/covers/a.jpg',
        playing: true,
      ),
    ]);
  });

  test('a cold start sends nothing before a song: the widget keeps the '
      'last one, whose Play resumes the session', () async {
    start(const PlayerIdle());
    states.add(const PlayerIdle());
    await pumpEventQueue();
    expect(widget.sent, isEmpty);
  });

  test('a player dismissed after a song says nothing is loaded', () async {
    start(const PlayerIdle());
    states
      ..add(_active(a))
      ..add(const PlayerIdle());
    await pumpEventQueue();
    expect(widget.sent, hasLength(2));
    expect(widget.sent.last, isNull);
  });

  test('pause and resume are sent; a change the widget does not show is '
      'not', () async {
    start(_active(a));
    states
      ..add(_active(a, volume: 0.5))
      ..add(_active(a, status: PlaybackStatus.paused))
      ..add(_active(a, status: PlaybackStatus.paused, volume: 0.2));
    await pumpEventQueue();
    expect(widget.sent.map((d) => d!.playing), [true, false]);
  });

  test('only a song playing shows Pause: loading and buffering show Play, '
      'as the button toggles from the media session', () async {
    start(PlayerLoading(b));
    states
      ..add(_active(b, status: PlaybackStatus.buffering))
      ..add(_active(b));
    await pumpEventQueue();
    expect(widget.sent.map((d) => d!.playing), [false, true]);
  });

  test('a song with no artist goes as empty, the widget names it', () async {
    start(_active(b));
    expect(widget.sent.single!.artist, '');
  });

  test('an error keeps the last song, paused', () async {
    start(_active(a));
    states.add(PlayerError(message: 'boom', lastTrack: a));
    await pumpEventQueue();
    expect(widget.sent.last!.title, 'Title a');
    expect(widget.sent.last!.playing, isFalse);
  });

  test('a new song is sent', () async {
    start(_active(a));
    states.add(_active(b));
    await pumpEventQueue();
    expect(widget.sent.map((d) => d!.title), ['Title a', 'Title b']);
  });
}
