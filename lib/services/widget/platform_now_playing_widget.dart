import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:troona/core/utils/app_logger.dart';
import 'package:troona/services/widget/now_playing_widget_port.dart';
import 'package:troona_widget/troona_widget.dart' as plugin;

/// The Android widget, through the troona_widget plugin. Elsewhere there is
/// no widget: nothing is sent.
final class PlatformNowPlayingWidget implements NowPlayingWidgetPort {
  static const _channel = MethodChannel(plugin.channelName);

  final bool _supported;

  PlatformNowPlayingWidget({bool? supported})
    : _supported = supported ?? defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> publish(NowPlayingWidgetData? data) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('publish', {
        if (data != null) ...{
          'title': data.title,
          'artist': data.artist,
          'artworkPath': data.artworkPath,
          'playing': data.playing,
        },
      });
    } on PlatformException catch (e) {
      appLogger.w('Widget not updated', error: e);
    } on MissingPluginException {
      // A test or an engine without plugins: no widget to update.
    }
  }
}
