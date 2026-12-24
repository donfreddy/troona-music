import 'dart:async';

import 'package:flutter/services.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/data/adapters/platform_track_edge_analyzer.dart';
import 'package:troona/features/player/domain/ports/track_edge_analyzer.dart';
import 'package:troona/features/player/domain/ports/track_loudness_analyzer.dart';
import 'package:troona/features/player/domain/services/loudness_meter.dart';

/// [TrackLoudnessAnalyzer] over the Android decoder (`TrackEdgesChannel.kt`,
/// `TrackLoudness.kt`).
final class PlatformTrackLoudnessAnalyzer implements TrackLoudnessAnalyzer {
  /// The decoder gives up after 30 s; this is in case it never answers.
  static const timeout = PlatformTrackEdgeAnalyzer.timeout;

  @override
  Future<List<double>> powersOf(Track track) async {
    final Map<String, Object?>? map;
    try {
      map = await PlatformTrackEdgeAnalyzer.channel
          .invokeMapMethod<String, Object?>('loudness', {
            'uri': track.uri,
            'path': track.path,
          })
          .timeout(timeout);
    } on PlatformException catch (e) {
      if (e.code == 'unreadable') throw UnreadableTrack(e.message ?? e.code);
      rethrow;
    }
    if (map == null) throw const UnreadableTrack('no answer');
    return powersFrom(map);
  }

  /// The powers [map] holds; throws [UnreadableTrack] when it does not
  /// hold them at the meter's segment length.
  static List<double> powersFrom(Map<String, Object?> map) {
    final (segment, powers) = (map['segmentMs'], map['powers']);
    if (segment != LoudnessMeter.segment.inMilliseconds || powers is! List) {
      throw const UnreadableTrack('malformed loudness');
    }
    return [for (final p in powers) p is num ? p.toDouble() : 0];
  }
}
