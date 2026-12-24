import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openly/data/local.dart';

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

extension Steps on WidgetTester {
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

  /// Back to the beginning of a page.
  Future<void> top() async {
    await drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 5000));
    await pumpAndSettle();
  }

  Future<void> back() => touch(find.byType(BackButton).hitTestable());
}

FakeBackend signedIn([Map<String, dynamic> profile = const {}]) => FakeBackend()..switchUser('u1', profile: profile);
