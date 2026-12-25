import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:troona/core/theme/app_theme.dart';
import 'package:troona/features/permissions/presentation/pages/permission_page.dart';
import 'package:troona/l10n/app_localizations.dart';
import 'package:troona/shared/widgets/glass_card.dart';

import '../../helpers/roboto.dart';
import '../../helpers/tablet.dart';

void main() {
  setUpAll(loadRoboto);

  Future<void> pump(WidgetTester tester, Size size) async {
    useWindow(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: robotoTheme(AppTheme.dark),
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const PermissionPage(),
      ),
    );
    // The hero may never rest: past every entrance is enough.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('a phone: the card between the page\'s margins', (tester) async {
    await pump(tester, const Size(360, 640));
    final card = tester.getRect(find.byType(GlassCard).first);
    expect(card.left, 16);
    expect(card.right, 344);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tablet: one centred column', (tester) async {
    await pump(tester, tablet);
    expectColumn(tester, find.byType(GlassCard).first, inset: 16, title: false);
  });
}
