import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openly/data/local.dart';
import 'package:openly/data/model.dart';
import 'package:openly/data/person.dart';
import 'package:openly/data/section.dart';
import 'package:openly/ui/cv_page.dart';
import 'package:openly/ui/opportunity_card.dart';

import 'fakes.dart';

/// A common phone, a small one, and a tablet.
const phone = Size(411, 890);
const smallPhone = Size(320, 600);
const tablet = Size(1024, 768);

Future<Setup> open(WidgetTester tester, {Size size = phone, double textScale = 1, FakeBackend? backend, LocalStore? kept}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final setup = await setUpStore(backend: backend, phone: kept);
  await tester.pumpWidget(setup.app);
  await tester.pumpAndSettle();
  return setup;
}

extension on WidgetTester {
  Future<void> touch(Finder f) async {
    await ensureVisible(f);
    await pumpAndSettle();
    await tap(f);
    await pumpAndSettle();
  }

  Future<void> tab(String name) => touch(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));

  /// Opens a page from the menu.
  Future<void> menu(String name) async {
    await tab('Menyu');
    await scrollTo(find.widgetWithText(ListTile, name));
    await touch(find.widgetWithText(ListTile, name));
  }

  /// Lists build only what is near the screen.
  Future<void> scrollTo(Finder f) async {
    for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
      await drag(find.byType(Scrollable).hitTestable().first, const Offset(0, -300));
      await pumpAndSettle();
    }
  }

  Future<void> back() => touch(find.byType(BackButton).hitTestable());
}

FakeBackend signedIn([Map<String, dynamic> profile = const {}]) => FakeBackend()..switchUser('u1', profile: profile);

void main() {
  testWidgets('lists, searches and filters', (tester) async {
    await open(tester);
    await tester.tab('Fürsətlər');
    expect(find.text('4 açıq fürsət'), findsOneWidget);
    expect(find.text('3 gün qalıb'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'gurcustan');
    await tester.pumpAndSettle();
    expect(find.byType(OpportunityCard), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Filtrləri təmizlə'));
    expect(find.text('4 açıq fürsət'), findsOneWidget);

    await tester.touch(find.byTooltip('Filtrlər'));
    await tester.touch(find.widgetWithText(ChoiceChip, 'Gürcüstan'));
    await tester.touch(find.text('1 nəticəyə bax'));
    expect(find.byType(OpportunityCard), findsOneWidget);
    await tester.touch(find.widgetWithText(InputChip, 'Gürcüstan'));
    expect(find.text('4 açıq fürsət'), findsOneWidget);
  });

  testWidgets('keeps a search and opens it from the first page', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.tab('Fürsətlər');
    await tester.enterText(find.byType(TextField), 'gurcustan');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Axtarışı saxla'));
    await tester.touch(find.text('Saxla'));
    expect(s.backend.tables[Section.searches]!.single['params'], 'q=gurcustan');
    await tester.touch(find.byTooltip('Axtarışı sil'));
    await tester.tab('Ana səhifə');
    await tester.scrollTo(find.text('gurcustan'));
    await tester.touch(find.text('gurcustan'));
    expect(find.text('1 nəticə'), findsOneWidget);
  });

  testWidgets('saves, asks for reminders once, and tracks the application', (tester) async {
    final s = await open(tester);
    await tester.tab('Fürsətlər');
    await tester.touch(find.byTooltip('Siyahıma əlavə et').first);
    expect(s.reminders.asked, 1);
    expect(s.store.saved, hasLength(1));
    await tester.tab('Siyahım');
    expect(find.text('Hamısı 1'), findsOneWidget);
    expect(find.textContaining('yalnız bu telefondadır'), findsOneWidget);
    await tester.touch(find.byTooltip('Statusu dəyiş'));
    await tester.touch(find.text('Müraciət edilib').last);
    expect(s.store.saved.values.single.status, 'applied');
  });

  testWidgets('opens the details, ticks a step and keeps a note', (tester) async {
    final s = await open(tester);
    await s.store.save('a');
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    expect(find.text('Son tarix 26 dekabr 2026, şənbə'), findsOneWidget);
    expect(find.text('Rəsmi səhifədə müraciət et'), findsOneWidget);
    await tester.touch(find.text('CV hazırdır'));
    expect(s.store.saved['a']!.checklist, ['cv']);
    await tester.enterText(find.byType(TextField).hitTestable(), 'Motivasiya məktubu');
    await tester.back();
    expect(s.store.saved['a']!.note, 'Motivasiya məktubu');
  });

  testWidgets('asks a question under an opening', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    await tester.scrollTo(find.text('Sual ver'));
    await tester.touch(find.text('Sual ver'));
    await tester.enterText(find.byType(TextField).at(0), 'Yaş limiti var?');
    await tester.enterText(find.byType(TextField).at(1), 'Mən 17 yaşındayam.');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Göndər'));
    expect(s.backend.asked.single['scope'], 'opportunity:a');
    expect(find.text('Yaş limiti var?'), findsOneWidget);
  });

  testWidgets('writes a letter by hand and with the assistant', (tester) async {
    final backend = signedIn()
      ..answers['questions'] = {
        'questions': [
          {'question': 'Niyə bu təlim?', 'why': 'Motivasiya'},
        ],
      }
      ..answers['draft'] = {
        'draft': 'Dear organisers',
        'tips': ['Yoxla'],
        'missing_info': <String>[],
      };
    final s = await open(tester, backend: backend);
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    await tester.scrollTo(find.text('Motivasiya məktubu'));
    await tester.touch(find.text('Motivasiya məktubu'));
    await tester.touch(find.text('Sualları hazırla'));
    await tester.enterText(find.byType(TextField), 'Çünki...');
    await tester.touch(find.text('Qaralama hazırla'));
    expect(find.text('Dear organisers'), findsOneWidget);
    await tester.back();
    expect(s.backend.row(Section.letters, 'a')!['content'], 'Dear organisers');
  });

  testWidgets('signs in, and says why it did not work', (tester) async {
    final s = await open(tester);
    await tester.tab('Menyu');
    await tester.touch(find.text('Daxil ol və ya hesab yarat'));
    final submit = find.widgetWithText(FilledButton, 'Daxil ol');
    await tester.touch(submit);
    expect(find.text('E-poçt ünvanı düzgün görünmür.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'aysel@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'sehv-sifre');
    await tester.touch(submit);
    expect(find.text('E-poçt və ya şifrə yanlışdır.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'dogru-sifre');
    await tester.touch(submit);
    expect(find.text('Aysel Məmmədova'), findsOneWidget);
    await tester.menu('Parametrlər');
    await tester.scrollTo(find.text('Hesabdan çıx'));
    await tester.touch(find.text('Hesabdan çıx'));
    expect(s.store.signedIn, isFalse);
  });

  testWidgets('signs in with Google, and says when it was not finished', (tester) async {
    final s = await open(tester);
    await tester.tab('Menyu');
    await tester.touch(find.text('Daxil ol və ya hesab yarat'));
    await tester.touch(find.text('Google ilə davam et'));
    expect(s.backend.calls, contains('google'));
    s.backend.failGoogle();
    await tester.pumpAndSettle();
    expect(find.text('Google ilə giriş tamamlanmadı. Yenidən cəhd et.'), findsOneWidget);
    s.backend.switchUser('u1');
    await tester.pumpAndSettle();
    expect(find.text('Aysel Məmmədova'), findsOneWidget);
  });

  testWidgets('a new student account waits for the e-mail', (tester) async {
    final s = await open(tester);
    await tester.tab('Menyu');
    await tester.touch(find.text('Daxil ol və ya hesab yarat'));
    await tester.touch(find.text('Hesab yarat'));
    await tester.touch(find.text('Xaricdə təhsil'));
    await tester.enterText(find.byType(TextFormField).at(0), 'Aysel Məmmədova');
    await tester.enterText(find.byType(TextFormField).at(1), 'aysel@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'dogru-sifre');
    await tester.touch(find.text('Qeydiyyatdan keç'));
    expect(s.backend.calls, contains('signUp aysel@example.com student'));
    expect(find.text('E-poçtunu təsdiqlə'), findsOneWidget);
  });

  testWidgets('fills in the profile and makes a CV', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.tab('Menyu');
    await tester.touch(find.text('Aysel Məmmədova'));
    await tester.touch(find.widgetWithText(FilterChip, 'Ekologiya'));
    await tester.touch(find.text('Yadda saxla'));
    expect(s.store.profile!.interests, ['environment']);
    await tester.touch(find.widgetWithText(Tab, 'Tərcihlər'));
    await tester.touch(find.widgetWithText(FilterChip, 'Təlim kursu'));
    expect(s.store.profile!.wantedKinds, ['training']);
    await tester.touch(find.widgetWithText(Tab, 'Mənim yolum'));
    expect(find.textContaining('Nailiyyətlər'), findsOneWidget);
    await tester.back();
    await tester.menu('CV-m');
    expect(find.text('PDF kimi göndər və ya saxla'), findsOneWidget);
    final p = Profile({
      'full_name': 'Aysel Məmmədova',
      'about': 'Könüllü. ' * 200,
      'prefs': {
        'skills': ['Liderlik'],
      },
    });
    final pdf = await tester.runAsync(() => cvPdf(p, cvParts(p, const [])));
    expect(String.fromCharCodes(pdf!.take(5)), '%PDF-');
  });

  testWidgets('writes, pins and deletes notes', (tester) async {
    final s = await open(tester);
    await tester.menu('Qeydlərim');
    await tester.touch(find.text('Yeni qeyd'));
    await tester.enterText(find.byType(TextField), 'Pasport üçün ASAN-a get');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Yadda saxla'));
    await tester.touch(find.byTooltip('Sanc'));
    expect(s.store.notes.single.pinned, isTrue);
    await tester.touch(find.byTooltip('Qeydi sil'));
    await tester.touch(find.text('Sil'));
    expect(s.store.notes, isEmpty);
  });

  testWidgets('shows the calendar, guides, programmes and the community', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.menu('Təqvim');
    expect(find.text('Dekabr 2026'), findsOneWidget);
    await tester.touch(find.byTooltip('Növbəti ay'));
    expect(find.text('Yanvar 2027'), findsOneWidget);
    await tester.back();
    await tester.menu('Bələdçilər və proqramlar');
    await tester.touch(find.byType(ListTile).hitTestable().first);
    await tester.scrollTo(find.text('Rəsmi mənbələr'));
    expect(find.text('Rəsmi mənbələr'), findsOneWidget);
    await tester.back();
    await tester.back();
    await tester.menu('İcma');
    expect(find.text('Leyla Əliyeva'), findsOneWidget);
    await tester.touch(find.text('İzlə').first);
    // Following needs an own community profile first.
    expect(find.text('İcma profili'), findsOneWidget);
    await tester.touch(find.text('Yadda saxla'));
    expect(s.backend.calls, contains('publish'));
  });

  testWidgets('answers about Openly without internet', (tester) async {
    await open(tester);
    await tester.menu('AI köməkçi');
    await tester.scrollTo(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'rezume');
    await tester.pumpAndSettle();
    expect(find.text('CV-də nələr olmalıdır?'), findsOneWidget);
  });

  testWidgets('leads a student from the roadmap to the plan', (tester) async {
    final s = await open(tester, backend: studentBackend());
    expect(find.text('0/16 addım tamamlanıb'), findsOneWidget);
    await tester.touch(find.widgetWithText(Tab, 'Təqaüdlər'));
    expect(find.text('DAAD'), findsOneWidget);
    await tester.touch(find.byTooltip('Siyahıma əlavə et').hitTestable().first);
    expect(s.store.savedScholarships, {'s1': 'planning'});
    await tester.touch(find.widgetWithText(Tab, 'Universitetlər'));
    await tester.touch(find.text('Müqayisə et').hitTestable().at(0));
    await tester.scrollTo(find.text('TU München'));
    await tester.touch(find.text('Müqayisə et').last);
    await tester.touch(find.text('Müqayisə et (2)'));
    expect(find.text('Ən sərfəli'), findsWidgets);
    await tester.back();
    await tester.touch(find.text('ELTE'));
    expect(find.text('Rəsmi səhifə'), findsOneWidget);
    await tester.back();
    await tester.touch(find.widgetWithText(Tab, 'Mənim planım'));
    await tester.touch(find.text('Seçilməyib').hitTestable().first);
    await tester.touch(find.text('Magistr'));
    expect(s.store.profile!.studentPrefs.level, 'master');
    await tester.scrollTo(find.text('DAAD'));
    expect(find.text('DAAD'), findsOneWidget);
    await tester.touch(find.widgetWithText(Tab, 'AI məsləhətçi'));
    expect(find.text('Planımı qur'), findsOneWidget);
  });

  testWidgets('without internet: a retry on a new phone, the kept list on a used one', (tester) async {
    final backend = FakeBackend()..offline = true;
    await open(tester, backend: backend);
    await tester.tab('Fürsətlər');
    expect(find.text('Fürsətlər yüklənmədi'), findsOneWidget);
    backend.offline = false;
    await tester.touch(find.text('Yenidən cəhd et'));
    expect(find.text('4 açıq fürsət'), findsOneWidget);
    backend.offline = true;
    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('Yenilənmədi'), findsOneWidget);
    expect(find.byType(OpportunityCard), findsWidgets);
  });

  // An overflow fails a widget test by itself, so walking through the pages is the check.
  for (final (name, size, scale) in [('small phone with large text', smallPhone, 1.6), ('tablet', tablet, 1.0), ('phone', phone, 1.3)]) {
    testWidgets('fits a $name', (tester) async {
      final backend = signedIn({
        'interests': ['digital'],
        'avatar_url': '',
        'prefs': {
          'languages': [
            {'name': 'İngilis', 'level': 'B2'},
          ],
          'skills': ['Komanda işi'],
          'experiences': [
            {'title': 'Yay düşərgəsi', 'org': 'Test', 'country': 'Gürcüstan', 'year': 2025},
          ],
        },
      });
      final s = await open(tester, size: size, textScale: scale, backend: backend);
      await s.store.save('a');
      await s.store.change(
        const Change.update(Section.saved, 'a', {'status': 'accepted', 'note': 'Uzun bir qeyd, iki sətrə də keçə bilər, çünki sənədlər çoxdur'}),
      );
      await s.store.addNote('Bir qeyd', 'pink');
      await tester.pumpAndSettle();
      Future<void> scrollThrough() async {
        for (var i = 0; i < 4; i++) {
          await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, -500));
          await tester.pumpAndSettle();
        }
      }

      for (final tab in ['Ana səhifə', 'Siyahım', 'Menyu', 'Fürsətlər']) {
        await tester.tab(tab);
        if (tab != 'Fürsətlər') await scrollThrough();
      }
      await tester.touch(find.byType(OpportunityCard).hitTestable().first);
      await scrollThrough();
      await tester.back();
      for (final page in ['Təqvim', 'İcma', 'AI köməkçi', 'CV-m', 'Qeydlərim', 'Parametrlər']) {
        // From the top of the menu.
        await tester.tab('Menyu');
        await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await tester.menu(page);
        await scrollThrough();
        await tester.back();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the student section fits a small phone with large text', (tester) async {
    final s = await open(tester, size: smallPhone, textScale: 1.6, backend: studentBackend());
    await s.store.change(const Change.insert(Section.shortlist, 'v1'));
    await s.store.updateProfile({
      'student_prefs': {'level': 'master', 'budget': 9000},
    });
    await tester.pumpAndSettle();
    for (final tab in ['Təqaüdlər', 'Universitetlər', 'Mənim planım', 'AI məsləhətçi', 'Yol xəritəsi']) {
      await tester.touch(find.widgetWithText(Tab, tab));
      for (var i = 0; i < 3; i++) {
        await tester.drag(find.byType(ListView).hitTestable().first, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('buttons are named, large enough and readable in both themes', (tester) async {
    final handle = tester.ensureSemantics();
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final backend in [
        signedIn({
          'interests': ['digital'],
        }),
        studentBackend(),
      ]) {
        final s = await open(tester, backend: backend);
        s.store.setTheme(theme);
        await s.store.save('a');
        await s.store.addNote('Bir qeyd', 'yellow');
        await tester.pumpAndSettle();
        for (final tab in [s.store.student ? 'Tələbə' : 'Ana səhifə', 'Fürsətlər', 'Siyahım', 'Menyu']) {
          await tester.tab(tab);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
    handle.dispose();
  });

  test('every logo is in the app', () {
    for (final name in ['Erasmus+', 'SALTO-Youth', 'UN Volunteers', 'JINR', 'EPFL', 'IFRC']) {
      expect(programLogo(name), isNotNull, reason: name);
    }
    expect(programLogo('Pivotal Research'), isNull);
  });
}
