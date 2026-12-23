@Tags(['screens'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openly/data/section.dart';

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

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    for (final student in [false, true]) {
      testWidgets('screens ${theme.name} ${student ? 'student' : 'regular'}', (tester) async {
        tester.view
          ..physicalSize = const Size(411, 890)
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(top: 32, bottom: 20);
        addTearDown(tester.view.reset);
        final backend = student
            ? studentBackend()
            : (FakeBackend()..switchUser(
                'u1',
                profile: {
                  'interests': ['digital', 'education'],
                  'headline': 'ADA Universitetində tələbə',
                  'about': 'İki il "Gənclər Evi"ndə könüllü olmuşam, ekologiya kampaniyaları təşkil etmişəm.',
                  'country': 'Azərbaycan',
                  'prefs': {
                    'occupation': 'student',
                    'school': 'ADA Universiteti',
                    'birth_year': 2005,
                    'languages': [
                      {'name': 'İngilis', 'level': 'B2'},
                    ],
                    'skills': ['Komanda işi', 'Fotoqrafiya'],
                    'experiences': [
                      {'title': 'Green Minds mübadiləsi', 'country': 'Gürcüstan', 'year': 2025},
                    ],
                  },
                },
              ));
        final s = await setUpStore(backend: backend);
        s.store.setTheme(theme);
        await s.store.save('a');
        await s.store.save('c');
        await s.store.setStatus('c', 'applied');
        await s.store.change(const Change.update(Section.saved, 'a', {'checklist': ['cv', 'passport'], 'note': 'CV qalıb.'}));
        await s.store.addNote('Cümə günü pasport üçün ASAN-a get', 'yellow');
        if (student) {
          await s.store.change(const Change.insert(Section.shortlist, 'v1'));
          await s.store.change(const Change.insert(Section.savedScholarships, 's1'));
          await s.store.updateProfile({'student_prefs': {'level': 'master', 'field': 'cs', 'ielts': 6, 'budget': 15000}});
        }
        await tester.pumpWidget(s.app);
        await tester.pumpAndSettle();
        final t = '${theme.name}${student ? '-s' : ''}';
        Future<void> press(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        if (student) {
          await shoot(tester, '1-roadmap-$t');
          for (final (i, tab) in ['Təqaüdlər', 'Universitetlər', 'Mənim planım', 'AI məsləhətçi'].indexed) {
            await press(find.widgetWithText(Tab, tab));
            await shoot(tester, '${i + 2}-tab-$t');
          }
          return;
        }
        await shoot(tester, '1-today-$t');
        await press(find.text('Fürsətlər').last);
        await shoot(tester, '2-list-$t');
        await press(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').first);
        await shoot(tester, '3-detail-$t');
        await press(find.byType(BackButton));
        await press(find.text('Menyu'));
        await shoot(tester, '4-menu-$t');
        for (final (i, page) in ['Təqvim', 'İcma', 'AI köməkçi', 'CV-m', 'Qeydlərim', 'Parametrlər'].indexed) {
          await press(find.widgetWithText(ListTile, page));
          await shoot(tester, '${i + 5}-page-$t');
          await press(find.byType(BackButton));
        }
        await tester.drag(find.byType(ListView).hitTestable().first, const Offset(0, 2000));
        await tester.pumpAndSettle();
        await press(find.text('Aysel Məmmədova'));
        await shoot(tester, 'x-profile-$t');
      });
    }
  }
}
