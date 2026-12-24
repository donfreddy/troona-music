import 'package:equatable/equatable.dart';

/// What the home screen widget shows: the song loaded and whether it plays.
final class NowPlayingWidgetData extends Equatable {
  final String title;

  /// Empty when the song has none: the widget says "Unknown artist".
  final String artist;
  final String? artworkPath;
  final bool playing;

  const NowPlayingWidgetData({
    required this.title,
    required this.artist,
    required this.artworkPath,
    required this.playing,
  });

  @override
  List<Object?> get props => [title, artist, artworkPath, playing];
}

/// The home screen widget, as Dart sees it.
abstract interface class NowPlayingWidgetPort {
  /// Shows [data], or "Resume listening" when null (nothing loaded).
  Future<void> publish(NowPlayingWidgetData? data);
}
