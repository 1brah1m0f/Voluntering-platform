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
}
