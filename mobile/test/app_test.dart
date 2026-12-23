import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openly/model.dart';
import 'package:openly/ui/opportunity_card.dart';

import 'fakes.dart';

/// A common phone, a small one, and a tablet.
const phone = Size(411, 890);
const smallPhone = Size(320, 600);
const tablet = Size(1024, 768);

Future<Setup> open(WidgetTester tester, {Size size = phone, double textScale = 1, FakeBackend? backend, Map<String, Object> kept = const {}}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final setup = await setUpStore(backend: backend, kept: kept);
  await tester.pumpWidget(setup.app);
  await tester.pumpAndSettle();
  return setup;
}

void main() {
  testWidgets('lists, searches and filters', (tester) async {
    await open(tester);
    expect(find.text('4 açıq fürsət'), findsOneWidget);
    expect(find.text('3 gün qalıb'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'gurcustan');
    await tester.pumpAndSettle();
    expect(find.byType(OpportunityCard), findsOneWidget);
    expect(find.text('Ekologiya üzrə gənclər mübadiləsi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filtrləri təmizlə'));
    await tester.pumpAndSettle();
    expect(find.text('4 açıq fürsət'), findsOneWidget);

    await tester.tap(find.byTooltip('Filtrlər'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Gürcüstan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 nəticəyə bax'));
    await tester.pumpAndSettle();
    expect(find.byType(OpportunityCard), findsOneWidget);
    await tester.tap(find.widgetWithText(InputChip, 'Gürcüstan'));
    await tester.pumpAndSettle();
    expect(find.text('4 açıq fürsət'), findsOneWidget);
  });

  testWidgets('saves, asks for reminders once, and tracks the application', (tester) async {
    final s = await open(tester);
    await tester.tap(find.byTooltip('Siyahıma əlavə et').first);
    await tester.pumpAndSettle();
    expect(s.reminders.asked, 1);
    expect(s.store.saved, hasLength(1));

    await tester.tap(find.text('Siyahım'));
    await tester.pumpAndSettle();
    expect(find.text('Hamısı 1'), findsOneWidget);
    expect(find.textContaining('yalnız bu telefondadır'), findsOneWidget);
    await tester.tap(find.byTooltip('Statusu dəyiş'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Müraciət edilib').last);
    await tester.pumpAndSettle();
    expect(s.store.saved.values.single.status, 'applied');
  });

  testWidgets('opens the details and keeps a note', (tester) async {
    final s = await open(tester);
    await s.store.save('a');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    await tester.pumpAndSettle();
    expect(find.text('Son tarix 26 dekabr 2026, şənbə'), findsOneWidget);
    expect(find.text('1–9 fevral 2027'), findsOneWidget);
    expect(find.text('Rəsmi səhifədə müraciət et'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Motivasiya məktubu');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(s.store.saved['a']!.note, 'Motivasiya məktubu');
  });

  testWidgets('signs in, and says why it did not work', (tester) async {
    final s = await open(tester);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daxil ol və ya hesab yarat'));
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Daxil ol');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('E-poçt ünvanı düzgün görünmür.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'aysel@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'sehv-sifre');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('E-poçt və ya şifrə yanlışdır.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'dogru-sifre');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Aysel Məmmədova'), findsOneWidget);
    await tester.tap(find.text('Hesabdan çıx'));
    await tester.pumpAndSettle();
    expect(s.store.signedIn, isFalse);
  });

  testWidgets('signs in with Google, and says when it was not finished', (tester) async {
    final s = await open(tester);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daxil ol və ya hesab yarat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google ilə davam et'));
    await tester.pumpAndSettle();
    expect(s.backend.calls, contains('google'));
    s.backend.failGoogle();
    await tester.pumpAndSettle();
    expect(find.text('Google ilə giriş tamamlanmadı. Yenidən cəhd et.'), findsOneWidget);
    s.backend.switchUser('u1');
    await tester.pumpAndSettle();
    expect(find.text('Aysel Məmmədova'), findsOneWidget);
  });

  testWidgets('a new account waits for the e-mail', (tester) async {
    final s = await open(tester);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daxil ol və ya hesab yarat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hesab yarat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Aysel Məmmədova');
    await tester.enterText(find.byType(TextFormField).at(1), 'aysel@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'dogru-sifre');
    await tester.tap(find.text('Qeydiyyatdan keç'));
    await tester.pumpAndSettle();
    expect(s.backend.calls, contains('signUp aysel@example.com'));
    expect(find.text('E-poçtunu təsdiqlə'), findsOneWidget);
  });

  testWidgets('without internet: a retry on a new phone, the kept list on a used one', (tester) async {
    final backend = FakeBackend()..offline = true;
    await open(tester, backend: backend);
    expect(find.text('Fürsətlər yüklənmədi'), findsOneWidget);
    backend.offline = false;
    await tester.tap(find.text('Yenidən cəhd et'));
    await tester.pumpAndSettle();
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
      final s = await open(tester, size: size, textScale: scale);
      await s.store.save('a');
      await s.store.setNote('a', 'Uzun bir qeyd, iki sətrə də keçə bilər, çünki sənədlər çoxdur');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtrlər'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      for (final tab in ['Siyahım', 'Profil', 'Fürsətlər']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(OpportunityCard).first);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('buttons are named, large enough and readable in both themes', (tester) async {
    final handle = tester.ensureSemantics();
    for (final theme in ['light', 'dark']) {
      final s = await open(tester, kept: {'theme': theme});
      await s.store.save('a');
      await tester.pumpAndSettle();
      for (final tab in ['Fürsətlər', 'Siyahım', 'Profil']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    }
    handle.dispose();
  });

  test('every logo is in the app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final name in ['Erasmus+', 'SALTO-Youth', 'UN Volunteers', 'JINR', 'EPFL', 'IFRC']) {
      expect(programLogo(name), isNotNull, reason: name);
    }
    expect(programLogo('Pivotal Research'), isNull);
  });
}
