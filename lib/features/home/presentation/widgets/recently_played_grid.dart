import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:troona/core/extensions/context_ext.dart';
import 'package:troona/core/theme/components/glass_theme.dart';
import 'package:troona/core/theme/semantic/app_colors.dart';
import 'package:troona/core/theme/semantic/app_spacing.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/player/presentation/bloc/player/player_bloc.dart';
import 'package:troona/shared/widgets/artwork_image.dart';
import 'package:troona/shared/widgets/entrance_fader.dart';

/// The songs played last, as compact cards (Spotify-style): two by two on a
/// phone, side by side on one line where a wider window has room for them.
///
/// Each card is tappable and launches playback of the selected track
/// within the recently-played context queue.
class RecentlyPlayedGrid extends StatelessWidget {
  final List<Track> tracks;

  const RecentlyPlayedGrid({super.key, required this.tracks});

  static const _most = 4;

  /// Narrowest card on one line: about a phone's own.
  static const double _minCard = 150;
  static const double _gap = AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final count = math.min(tracks.length, _most);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final oneLine =
              constraints.maxWidth >= count * (_minCard + _gap) - _gap;
          final across = oneLine ? math.max(2, count) : 2;
          return Column(
            children: [
              // Full rows only.
              for (var first = 0; first + across <= count; first += across) ...[
                if (first > 0) const SizedBox(height: _gap),
                Row(
                  children: [
                    for (var i = first; i < first + across; i++) ...[
                      if (i > first) const SizedBox(width: _gap),
                      Expanded(
                        child: EntranceFader.staggered(
                          index: i,
                          slideY: 0.03,
                          child: _RecentCard(
                            track: tracks[i],
                            onTap: () => _play(context, i),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  void _play(BuildContext context, int index) {
    context.read<PlayerBloc>().add(
      PlayTrackRequested(
        tracks[index],
        contextQueue: tracks,
        contextIndex: index,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _RecentCard extends StatelessWidget {
  final Track track;
  final VoidCallback onTap;

  const _RecentCard({required this.track, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final glass = GlassTheme.content(context);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: glass.fill,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              // Artwork
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 38,
                  child: ArtworkImage(track.artworkPath, width: 38, height: 38),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              // Track info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      style: TextStyle(
                        color: context.colors.labelPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      context.artistName(track.artist),
                      style: TextStyle(
                        color: context.colors.labelSecondary,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
