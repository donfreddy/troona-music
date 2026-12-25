import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:troona/core/theme/app_theme.dart';
import 'package:troona/features/home/presentation/widgets/recently_played_grid.dart';
import 'package:troona/features/player/presentation/bloc/player/player_bloc.dart';
import 'package:troona/l10n/app_localizations.dart';

import '../../helpers/fake_player.dart';
import '../../helpers/tablet.dart';

void main() {
  /// [count] songs played, in a window [width] dp wide.
  Future<FakeAudioPort> pump(
    WidgetTester tester, {
    required int count,
    required double width,
  }) async {
    useWindow(tester, Size(width, 800));
    final (:player, :port) = await testPlayer(addTearDown);
    await tester.pumpWidget(
      BlocProvider<PlayerBloc>.value(
        value: player,
        child: MaterialApp(
          theme: AppTheme.dark,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: RecentlyPlayedGrid(
                tracks: [
                  for (var i = 0; i < count; i++)
                    testTrack('$i', durationMs: 1000),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return port;
  }

  /// The cards shown, row by row: each the place of its song.
  List<List<int>> rows(WidgetTester tester) {
    final byTop = <double, List<int>>{};
    for (var i = 0; i < 10; i++) {
      final title = find.text('Title $i');
      if (title.evaluate().isEmpty) continue;
      (byTop[tester.getTopLeft(title).dy] ??= []).add(i);
    }
    return byTop.values.toList();
  }

  for (final (width, count, expected) in [
    // A phone: two by two, full rows only.
    (
      360.0,
      4,
      [
        [0, 1],
        [2, 3],
      ],
    ),
    (
      360.0,
      3,
      [
        [0, 1],
      ],
    ),
    (
      448.0,
      4,
      [
        [0, 1],
        [2, 3],
      ],
    ),
    // An unfolded phone, a tablet: one line.
    (
      673.0,
      4,
      [
        [0, 1, 2, 3],
      ],
    ),
    (
      1280.0,
      4,
      [
        [0, 1, 2, 3],
      ],
    ),
    (
      1280.0,
      3,
      [
        [0, 1, 2],
      ],
    ),
    (
      1280.0,
      2,
      [
        [0, 1],
      ],
    ),
    // Home shows the section from two songs on.
    (1280.0, 1, <List<int>>[]),
    (1280.0, 0, <List<int>>[]),
    (360.0, 0, <List<int>>[]),
  ]) {
    testWidgets('songs: $count, window: $width dp', (tester) async {
      await pump(tester, count: count, width: width);
      expect(rows(tester), expected);
    });
  }

  testWidgets('never more than four', (tester) async {
    await pump(tester, count: 8, width: 1280);
    expect(rows(tester), [
      [0, 1, 2, 3],
    ]);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('$width dp: a tap plays the songs shown, from that one', (
      tester,
    ) async {
      final port = await pump(tester, count: 4, width: width);
      await tester.tap(find.text('Title 2'));
      await tester.pump();
      expect(
        [for (final t in port.lastSetQueue!.tracks) t.id],
        ['0', '1', '2', '3'],
      );
      expect(port.lastSetQueue!.startIndex, 2);
    });
  }
}
