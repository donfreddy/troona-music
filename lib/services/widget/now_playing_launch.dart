import 'dart:async';

import 'package:flutter/services.dart';
import 'package:troona/core/utils/app_logger.dart';

/// Taps on the home screen widget, which open the app on Now Playing. A
/// tap waits until taken: on a cold start it comes long before the app can
/// show a page.
abstract interface class NowPlayingLaunchPort {
  /// Whether a tap waits, taken once; false when there is no way to ask
  /// (no activity, another platform).
  Future<bool> take();

  /// Fires each time a new tap waits.
  Stream<void> get offered;
}

/// The Android side (`NowPlayingLaunchChannel.kt`); any failure is no tap.
final class PlatformNowPlayingLaunch implements NowPlayingLaunchPort {
  static const _channel = MethodChannel('troona/now_playing_launch');

  final _offers = StreamController<void>.broadcast();

  PlatformNowPlayingLaunch() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'offered') _offers.add(null);
    });
  }

  @override
  Stream<void> get offered => _offers.stream;

  @override
  Future<bool> take() async {
    try {
      return await _channel.invokeMethod<bool>('take') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      appLogger.w('Widget tap not read', error: e);
      return false;
    }
  }
}

/// Takes the widget's taps and runs [onLaunch] for each: the one waiting
/// when [start] is called (a cold start), then each one offered after.
final class NowPlayingLaunchHandler {
  final NowPlayingLaunchPort _port;
  final void Function() _onLaunch;

  StreamSubscription<void>? _offers;

  NowPlayingLaunchHandler({
    required NowPlayingLaunchPort port,
    required void Function() onLaunch,
  }) : _port = port,
       _onLaunch = onLaunch;

  void start() {
    _offers ??= _port.offered.listen((_) => unawaited(_take()));
    unawaited(_take());
  }

  Future<void> _take() async {
    if (await _port.take() && _offers != null) _onLaunch();
  }

  Future<void> dispose() async {
    final offers = _offers;
    _offers = null;
    await offers?.cancel();
  }
}
