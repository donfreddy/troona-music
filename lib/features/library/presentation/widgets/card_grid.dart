import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:troona/core/theme/semantic/app_spacing.dart';

/// [columns] square covers across, each cell as tall as its cover and the
/// [textHeight] under it: no room left empty between the rows, unless
/// [aspectRatio] asks for some, and the place of the nth card is known (the
/// Library's index jumps to it).
class CardGrid extends SliverGridDelegate {
  final int columns;
  final double textHeight;

  /// Width of a cell over its height, at most: 1 adds nothing to its cover
  /// and its text, less leaves room under them.
  final double aspectRatio;

  const CardGrid({
    required this.columns,
    required this.textHeight,
    this.aspectRatio = 1,
  });

  static const double _across = AppSpacing.md;
  static const double _down = AppSpacing.lg;

  /// Album covers across a [window] this wide: at least two, as on a phone,
  /// and none wider than 210 dp. Counted from the window, not from the room
  /// the grid gets: the Library's index takes some of it, and pages would
  /// not agree.
  static int albumsAcross(double window) => _fit(window, least: 2, widest: 210);

  /// As [albumsAcross], none wider than 140 dp. At least three: a circle
  /// reads at a third of a phone's width, and twice as many artists fit on
  /// a screen.
  static int artistsAcross(double window) =>
      _fit(window, least: 3, widest: 140);

  static int _fit(double window, {required int least, required double widest}) {
    final room = window - 2 * AppSpacing.lg;
    return math.max(least, ((room + _across) / (widest + _across)).ceil());
  }

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final cell =
        (constraints.crossAxisExtent - _across * (columns - 1)) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: _across,
      mainAxisSpacing: _down,
      mainAxisExtent: math.max(cell + textHeight, cell / aspectRatio),
    ).getLayout(constraints);
  }

  @override
  bool shouldRelayout(CardGrid old) =>
      old.columns != columns ||
      old.textHeight != textHeight ||
      old.aspectRatio != aspectRatio;
}
