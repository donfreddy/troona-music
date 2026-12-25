import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 10 inch tablet held sideways: the widest window the pages are checked
/// in.
const tablet = Size(1280, 800);

/// Lays the app out in a window of [size] dp, until the test ends.
void useWindow(WidgetTester tester, Size size) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
}

/// Expects a page of rows or a form, shown on a [tablet], to keep to its
/// centred column: 640 dp wide, from 320 to 960.
///
/// [items] span it, less [inset] on each side, and the large title, if the
/// page has one, starts with their text.
void expectColumn(
  WidgetTester tester,
  Finder items, {
  double inset = 0,
  bool title = true,
}) {
  expect(items, findsWidgets);
  for (var i = 0; i < items.evaluate().length; i++) {
    final rect = tester.getRect(items.at(i));
    expect(rect.left, closeTo(320 + inset, 0.5), reason: 'left of item $i');
    expect(rect.right, closeTo(960 - inset, 0.5), reason: 'right of item $i');
  }
  if (title) {
    final large = find.descendant(
      of: find.byType(FittedBox),
      matching: find.byType(Text),
    );
    expect(tester.getTopLeft(large.first).dx, closeTo(336, 0.5));
  }
  expect(tester.takeException(), isNull);
}
