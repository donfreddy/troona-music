import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:troona/services/widget/now_playing_launch.dart';

final class _FakeLaunch implements NowPlayingLaunchPort {
  final _offers = StreamController<void>.broadcast();
  var waiting = false;

  void tap() {
    waiting = true;
    _offers.add(null);
  }

  @override
  Stream<void> get offered => _offers.stream;

  @override
  Future<bool> take() async {
    final was = waiting;
    waiting = false;
    return was;
  }
}

void main() {
  test('the tap a cold start was launched from is taken at start', () async {
    final port = _FakeLaunch()..waiting = true;
    var opened = 0;
    final handler = NowPlayingLaunchHandler(
      port: port,
      onLaunch: () => opened++,
    )..start();
    await pumpEventQueue();
    expect(opened, 1);
    await handler.dispose();
  });

  test(
    'each tap while running opens once; none waiting opens nothing',
    () async {
      final port = _FakeLaunch();
      var opened = 0;
      final handler = NowPlayingLaunchHandler(
        port: port,
        onLaunch: () => opened++,
      )..start();
      await pumpEventQueue();
      expect(opened, 0);
      port.tap();
      await pumpEventQueue();
      port.tap();
      await pumpEventQueue();
      expect(opened, 2);
      await handler.dispose();
    },
  );

  test('a tap after dispose does nothing', () async {
    final port = _FakeLaunch();
    var opened = 0;
    final handler = NowPlayingLaunchHandler(
      port: port,
      onLaunch: () => opened++,
    )..start();
    await handler.dispose();
    port.tap();
    await pumpEventQueue();
    expect(opened, 0);
  });
}
