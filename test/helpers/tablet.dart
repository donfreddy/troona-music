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
