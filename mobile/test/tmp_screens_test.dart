import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'helpers.dart';

void main() {
  const size = Size(822, 1780);
  Future<void> shoot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & size);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/screens/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('pictures ${theme.name}', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 2
        ..padding = const FakeViewPadding(top: 64, bottom: 40);
      addTearDown(tester.view.reset);
      final rows = (jsonDecode(File('test/tmp_rows.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
      final s = await setUpStore(backend: FakeBackend(openings: rows));
      s.store.setTheme(theme);
      await tester.pumpWidget(s.app);
      await tester.pumpAndSettle();
      final t = theme.name;
      Future<void> down(double by) async {
        await tester.drag(find.byType(Scrollable).hitTestable().first, Offset(0, -by));
        await tester.pumpAndSettle();
      }

      await shoot(tester, 'a-home-$t');
      await tester.tab('Fürsətlər');
      await tester.touch(find.textContaining('Azərbaycanda'));
      await shoot(tester, 'b-list-$t');
      await tester.scrollTo(find.text('ASAN könüllüsü ol'));
      await tester.touch(find.text('ASAN könüllüsü ol'));
      await shoot(tester, 'c-opening1-$t');
      await down(620);
      await shoot(tester, 'c-opening2-$t');
      await tester.back();
      await tester.menu('Yerli proqramlar');
      await shoot(tester, 'd-local1-$t');
      await tester.scrollTo(find.text('Qəbulu əvvəlcə dəqiqləşdir'));
      await down(300);
      await shoot(tester, 'd-local2-$t');
      await tester.scrollTo(find.text('Metro könüllüləri'));
      await down(200);
      await shoot(tester, 'd-local3-$t');
      await tester.touch(find.text('Metro könüllüləri'));
      await shoot(tester, 'e-metro1-$t');
      await down(620);
      await shoot(tester, 'e-metro2-$t');
      await tester.back();
      await tester.back();
      await tester.tab('AI çat');
      await tester.enterText(find.byType(TextField).hitTestable(), 'Metroda könüllü olmaq olar?');
      await tester.pumpAndSettle();
      await tester.touch(find.byTooltip('Göndər'));
      await shoot(tester, 'f-chat-$t');
    });
  }
}
