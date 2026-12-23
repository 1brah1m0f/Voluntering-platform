import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';
import '../helpers.dart';

void main() {
  testWidgets('buttons are named, large enough and readable in both themes', (tester) async {
    final handle = tester.ensureSemantics();
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final backend in [
        signedIn({
          'interests': ['digital'],
          'about': 'Könüllü',
        }),
        FakeBackend(),
      ]) {
        final s = await open(tester, backend: backend);
        s.store.setTheme(theme);
        await s.store.save('a');
        await s.store.addNote('Bir qeyd', 'yellow');
        await tester.pumpAndSettle();
        Future<void> check(String where) async {
          for (final guideline in [labeledTapTargetGuideline, androidTapTargetGuideline, textContrastGuideline]) {
            await expectLater(tester, meetsGuideline(guideline), reason: where);
          }
        }

        for (final tab in ['Ana səhifə', 'Fürsətlər', 'AI çat', 'Siyahım', 'Menyu']) {
          await tester.tab(tab);
          await check(tab);
        }
        await tester.menu('Qeydlərim');
        await check('Qeydlərim');
        await tester.back();
        if (s.store.signedIn) {
          await tester.tab('Ana səhifə');
          await tester.touch(find.byTooltip('Profil'));
          await check('Profil');
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
    handle.dispose();
  });
}
