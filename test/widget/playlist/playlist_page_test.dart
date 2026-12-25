import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:troona/core/di/injection.dart';
import 'package:troona/core/error/failures.dart';
import 'package:troona/core/theme/app_theme.dart';
import 'package:troona/features/library/domain/entities/playlist.dart';
import 'package:troona/features/library/domain/entities/track.dart';
import 'package:troona/features/library/domain/repositories/library_repository.dart';
import 'package:troona/features/library/domain/use_cases/get_tracks_by_ids_use_case.dart';
import 'package:troona/features/library/presentation/bloc/library/library_bloc.dart';
import 'package:troona/features/playlist/presentation/bloc/playlist/playlist_bloc.dart';
import 'package:troona/features/playlist/presentation/pages/playlist_page.dart';
import 'package:troona/features/playlist/presentation/widgets/playlist_card.dart';
import 'package:troona/l10n/app_localizations.dart';
import 'package:troona/shared/widgets/artwork_image.dart';

import '../../helpers/fake_player.dart';
import '../../helpers/fake_smart.dart';
import '../../helpers/roboto.dart';
import '../../helpers/tablet.dart';

/// Each song on an album of its own, with a cover.
final class _Covers extends Fake implements LibraryRepository {
  @override
  Future<Either<Failure, List<Track>>> getTracksByIds(List<String> ids) async =>
      right([
        for (final id in ids)
          Track(
            id: id,
            title: 'Title $id',
            artist: 'Artist',
            artistId: 1,
            album: 'Album $id',
            albumId: int.parse(id),
            path: '/music/$id.mp3',
            uri: 'content://$id',
            size: 1,
            durationMs: 1000,
            fileName: '$id.mp3',
            artworkPath: '/covers/$id.jpg',
          ),
      ]);
}

void main() {
  setUpAll(loadRoboto);

  /// Twelve playlists of four albums, in a window [width] dp wide.
  Future<void> pump(
    WidgetTester tester,
    double width, {
    double textScale = 1,
  }) async {
    useWindow(tester, Size(width, 800));
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    getIt.registerSingleton(GetTracksByIdsUseCase(_Covers()));
    addTearDown(getIt.reset);
    final playlists = MemoryPlaylists();
    for (var i = 0; i < 12; i++) {
      playlists.stored['p$i'] = Playlist(
        id: 'p$i',
        name: 'Playlist $i',
        trackIds: const ['1', '2', '3', '4'],
      );
    }
    final bloc = PlaylistBloc(repo: playlists)..add(PlaylistListRequested());
    final library = idleLibraryBloc();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      unawaited(bloc.close());
      unawaited(library.close());
    });
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: bloc),
          BlocProvider<LibraryBloc>.value(value: library),
        ],
        child: MaterialApp(
          theme: robotoTheme(AppTheme.dark),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PlaylistPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  /// How many playlists share the first row.
  int across(WidgetTester tester) {
    final cards = find.byType(PlaylistCard);
    final top = tester.getTopLeft(cards.first).dy;
    return [
      for (var i = 0; i < cards.evaluate().length; i++)
        if (tester.getTopLeft(cards.at(i)).dy == top) i,
    ].length;
  }

  for (final (width, expected) in [
    (320.0, 2),
    (360.0, 2),
    (448.0, 2),
    (673.0, 3),
    (690.0, 4),
    (800.0, 4),
    (1280.0, 6),
  ]) {
    testWidgets('$width dp: $expected playlists across, each mosaic filling '
        'its square', (tester) async {
      await pump(tester, width);
      expect(across(tester), expected);

      final cards = find.byType(PlaylistCard);
      final Size(width: cell, :height) = tester.getSize(cards.first);
      expect(
        cell,
        closeTo((width - 32 - 12 * (expected - 1)) / expected, 0.01),
      );
      expect(height, closeTo(cell / 0.70, 0.01));
      final tiles = find.descendant(
        of: cards.first,
        matching: find.byType(ArtworkImage),
      );
      expect(tiles, findsNWidgets(4));
      for (var i = 0; i < 4; i++) {
        // Two by two, a hairline between them.
        expect(tester.getSize(tiles.at(i)), Size.square((cell - 1.5) / 2));
      }
    });
  }

  testWidgets('more across as a phone unfolds, the page open', (tester) async {
    await pump(tester, 412);
    expect(across(tester), 2);
    tester.view.physicalSize = tablet;
    await tester.pumpAndSettle();
    expect(across(tester), 6);
    expect(tester.takeException(), isNull);
  });

  // The narrowest cells for two, three and four across.
  for (final width in [320.0, 465.0, 687.0]) {
    testWidgets('$width dp, text x2.0: both lines whole under every cover', (
      tester,
    ) async {
      await pump(tester, width, textScale: 2);
      final cards = find.byType(PlaylistCard);
      expect(cards, findsWidgets);
      final lines = find.descendant(
        of: cards.first,
        matching: find.byType(Text),
      );
      expect(lines, findsNWidgets(2));
      expect(
        tester.getBottomLeft(lines.last).dy,
        lessThanOrEqualTo(tester.getBottomLeft(cards.first).dy + 0.01),
      );
    });
  }
}
