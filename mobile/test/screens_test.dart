@Tags(['screens'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// Draws the main screens to build/screens, to look at the design without a phone:
/// flutter test --tags screens --run-skipped
void main() {
  Future<void> font(String family, String path) async {
    final bytes = File(path).readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }

  setUpAll(() async {
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      await font('Onest', 'assets/fonts/Onest-$w.ttf');
    }
    final icons = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await font('MaterialIcons', icons);
  });

  Future<void> shoot(WidgetTester tester, String name) async {
    // Pictures are decoded outside the test's own clock.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & const Size(411, 890));
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/screens/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final theme in ['light', 'dark']) {
    testWidgets('screens $theme', (tester) async {
      tester.view
        ..physicalSize = const Size(411, 890)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(top: 32, bottom: 20);
      addTearDown(tester.view.reset);
      final s = await setUpStore(kept: {'theme': theme});
      await s.store.save('a');
      await s.store.save('c');
      await s.store.setStatus('c', 'applied');
      await s.store.setNote('a', 'Motivasiya məktubu hazırdır, CV qalıb.');
      await tester.pumpWidget(s.app);
      await tester.pumpAndSettle();
      await shoot(tester, '1-list-$theme');
      await tester.tap(find.byTooltip('Filtrlər'));
      await tester.pumpAndSettle();
      await shoot(tester, '2-filters-$theme');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').first);
      await tester.pumpAndSettle();
      await shoot(tester, '3-detail-$theme');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siyahım'));
      await tester.pumpAndSettle();
      await shoot(tester, '4-saved-$theme');
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await shoot(tester, '5-profile-$theme');
      await tester.tap(find.text('Daxil ol və ya hesab yarat'));
      await tester.pumpAndSettle();
      await shoot(tester, '6-auth-$theme');
    });
  }
}
