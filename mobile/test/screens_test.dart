@Tags(['screens'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openly/data/content.dart';
import 'package:openly/data/documents.dart';
import 'package:openly/data/section.dart';
import 'package:openly/ui/story.dart';
import 'package:openly/ui/world_map.dart';

import 'fakes.dart';

/// Draws the main screens to build/screens, to look at the design without a phone:
/// flutter test --tags screens --run-skipped
void main() {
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
    for (final guest in [false, true]) {
      testWidgets('screens ${theme.name} ${guest ? 'guest' : 'person'}', (tester) async {
        tester.view
          ..physicalSize = const Size(411, 890)
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(top: 32, bottom: 20);
        addTearDown(tester.view.reset);
        final backend = guest
            ? FakeBackend()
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
        if (!guest) {
          await s.store.save('a');
          await s.store.save('c');
          await s.store.save('b');
          await s.store.setStatus('c', 'applied');
          await s.store.change(
            const Change.update(Section.saved, 'a', {
              'checklist': ['cv', 'passport'],
              'note': 'CV qalıb.',
            }),
          );
          await s.store.addNote('Pasport\nCümə günü ASAN-a get, şəkil və köhnə pasportu götür', 'yellow');
          await s.store.addNote('Leyladan tövsiyə məktubu istə', 'sky');
          await s.store.addNote('Tbilisi üçün suallar\n1. Yataqxana var?\n2. Bilet pulu nə vaxt qaytarılır?\n3. Vegetarian yemək', 'mint');
        }
        await tester.pumpWidget(s.app);
        await tester.pumpAndSettle();
        final t = '${theme.name}${guest ? '-guest' : ''}';
        Future<void> press(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        Future<void> down([double by = 640]) async {
          await tester.drag(find.byType(Scrollable).hitTestable().first, Offset(0, -by));
          await tester.pumpAndSettle();
        }

        Future<void> tab(String name) => press(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));

        await shoot(tester, 'a1-home-$t');
        await down();
        await shoot(tester, 'a2-home-$t');
        await tab('Fürsətlər');
        await shoot(tester, 'b1-list-$t');
        await tab('AI çat');
        await shoot(tester, 'c1-chat-$t');
        await tester.enterText(find.byType(TextField).hitTestable(), 'Bu həftə nə bağlanır?');
        await tester.pumpAndSettle();
        await press(find.byTooltip('Göndər'));
        await shoot(tester, 'c2-chat-$t');
        if (guest) return;
        await tab('Fürsətlər');
        await press(find.text('Xəritə'));
        await shoot(tester, 'b2-map-$t');
        await press(find.byWidgetPredicate((w) => w is CountryPin && w.country == 'İtaliya'));
        await shoot(tester, 'b3-map-$t');
        await press(find.byType(BackButton));
        await press(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').hitTestable());
        await shoot(tester, 'b4-detail-$t');
        await press(find.byType(BackButton));
        await tab('Siyahım');
        await shoot(tester, 'd1-saved-$t');
        await tab('Menyu');
        await shoot(tester, 'd2-menu-$t');
        for (final (i, page) in ['Bələdçilər və proqramlar', 'Qeydlərim', 'Parametrlər'].indexed) {
          await press(find.widgetWithText(ListTile, page));
          await shoot(tester, 'e${i + 1}-page-$t');
          await press(find.byType(BackButton));
        }
        s.store.shelve((shelf) => shelf.add(DocKind.passport, 'Pasport.jpg', Uint8List(900000)));
        s.store.shelve((shelf) => shelf.add(DocKind.cv, 'Aysel Məmmədova CV.pdf', Uint8List(120000)));
        await press(find.widgetWithText(ListTile, 'Sənədlərim'));
        await shoot(tester, 'g1-documents-$t');
        await press(find.byType(BackButton));
        await press(find.widgetWithText(ListTile, 'Sən hansı könüllüsən?'));
        await shoot(tester, 'h1-quiz-$t');
        for (var i = 0; i < 5; i++) {
          await press(find.text(Content.all.questions[i].answers[0]));
        }
        await shoot(tester, 'h2-quiz-$t');
        await press(find.text('Story-də paylaş'));
        await shoot(tester, 'i0-story-$t');
        await press(find.byType(BackButton));
        await press(find.byType(BackButton));
        if (theme == ThemeMode.light) {
          final stories = [
            for (final o in s.store.opportunities.take(2)) ...Story.about(o, today),
            const Story(
              name: '',
              big: '4',
              headline: 'ölkədə proqramda olmuşam',
              facts: ['İtaliya', 'Türkiyə', 'Polşa', 'Gürcüstan'],
              countries: ['İtaliya', 'Türkiyə', 'Polşa', 'Gürcüstan'],
            ),
          ];
          for (final (i, story) in stories.indexed) {
            await tester.pumpWidget(
              Center(
                child: Directionality(textDirection: TextDirection.ltr, child: StoryPicture(story, StoryLook.values[i % 3])),
              ),
            );
            await shoot(tester, 'j$i-story');
          }
          await tester.pumpWidget(s.app);
          await tester.pumpAndSettle();
        }
        await tab('Ana səhifə');
        await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await press(find.byTooltip('Profil'));
        await shoot(tester, 'f1-profile-$t');
        await down();
        await shoot(tester, 'f2-profile-$t');
        await down();
        await shoot(tester, 'f3-profile-$t');
      });
    }
  }
}
