import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:troona/features/library/presentation/widgets/card_grid.dart';

const _text = 40.0;

/// [columns] cards across in [width] dp, [_text] dp of text under each.
SliverGridLayout _layout(int columns, double width) =>
    CardGrid(columns: columns, textHeight: _text).layoutIn(width);

double _cell(int columns, double width) =>
    _layout(columns, width).getGeometryForChildIndex(0).crossAxisExtent;

extension on CardGrid {
  SliverGridLayout layoutIn(double width) => getLayout(
    SliverConstraints(
      axisDirection: AxisDirection.down,
      growthDirection: GrowthDirection.forward,
      userScrollDirection: ScrollDirection.idle,
      scrollOffset: 0,
      precedingScrollExtent: 0,
      overlap: 0,
      remainingPaintExtent: 800,
      crossAxisExtent: width,
      crossAxisDirection: AxisDirection.right,
      viewportMainAxisExtent: 800,
      remainingCacheExtent: 1000,
      cacheOrigin: 0,
    ),
  );
}

void main() {
  test('a phone keeps two albums and three artists across', () {
    for (final window in [320.0, 360.0, 375.0, 393.0, 412.0, 430.0, 448.0]) {
      expect(CardGrid.albumsAcross(window), 2, reason: '$window dp');
      expect(CardGrid.artistsAcross(window), 3, reason: '$window dp');
    }
  });

  for (final (window, albums, artists) in [
    // Unfolded phones, then tablets upright and sideways.
    (673.0, 3, 5),
    (690.0, 4, 5),
    (800.0, 4, 6),
    (1024.0, 5, 7),
    (1133.0, 6, 8),
    (1280.0, 6, 9),
  ]) {
    test('$window dp: $albums albums and $artists artists across', () {
      expect(CardGrid.albumsAcross(window), albums);
      expect(CardGrid.artistsAcross(window), artists);
    });
  }

  test('at any width, no cover wider than 210 dp for an album and 140 for an '
      'artist, none smaller than on the narrowest phone', () {
    for (var window = 320.0; window <= 2000; window++) {
      // What a page leaves the grid: 16 dp on each side, or 16 and 28 with
      // the Library's index down the right edge.
      for (final margins in [32.0, 44.0]) {
        final reason = '$window dp, $margins of margins';
        final room = window - margins;
        expect(
          _cell(CardGrid.albumsAcross(window), room),
          inInclusiveRange(_cell(2, 320 - 44), 210),
          reason: reason,
        );
        expect(
          _cell(CardGrid.artistsAcross(window), room),
          inInclusiveRange(_cell(3, 320 - 44), 140),
          reason: reason,
        );
      }
    }
  });

  test('cells fill the width, each its square cover and its text', () {
    final layout = _layout(6, 1248);
    final last = layout.getGeometryForChildIndex(5);
    expect(last.scrollOffset, 0);
    expect(last.crossAxisOffset + last.crossAxisExtent, closeTo(1248, 0.01));
    expect(last.mainAxisExtent, last.crossAxisExtent + _text);

    // The seventh card starts the second row, 16 dp under the first.
    final seventh = layout.getGeometryForChildIndex(6);
    expect(seventh.crossAxisOffset, 0);
    expect(seventh.scrollOffset, last.mainAxisExtent + 16);
  });

  test('a cell given a proportion keeps it, until its text needs more', () {
    double height(double text) => CardGrid(
      columns: 2,
      textHeight: text,
      aspectRatio: 0.70,
    ).layoutIn(328).getGeometryForChildIndex(0).mainAxisExtent;

    // 158 dp wide.
    expect(height(40), closeTo(158 / 0.70, 0.01));
    expect(height(67), closeTo(158 / 0.70, 0.01));
    expect(height(80), 158 + 80);
  });

  test(
    'laid out again when its columns, its text or its proportion change',
    () {
      const grid = CardGrid(columns: 2, textHeight: 40);
      bool relaid(CardGrid next) => next.shouldRelayout(grid);
      expect(relaid(const CardGrid(columns: 2, textHeight: 40)), isFalse);
      expect(relaid(const CardGrid(columns: 3, textHeight: 40)), isTrue);
      expect(relaid(const CardGrid(columns: 2, textHeight: 80)), isTrue);
      expect(
        relaid(const CardGrid(columns: 2, textHeight: 40, aspectRatio: 0.70)),
        isTrue,
      );
    },
  );
}
