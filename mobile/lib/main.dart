import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/backend.dart';
import 'data/config.dart';
import 'data/content.dart';
import 'data/local.dart';
import 'data/reminders.dart';
import 'data/store.dart';
import 'data/world.dart';
import 'theme.dart';
import 'ui/detail_page.dart';
import 'ui/shell.dart';

final _navigator = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
    throw StateError('Build with --dart-define-from-file=.env (see mobile/README.md)');
  }
  Content.load(await rootBundle.loadString('assets/content.json'));
  final store = Store(
    backend: await SupabaseBackend.start(),
    reminders: PhoneReminders(),
    local: FileStore(Directory('${(await getApplicationSupportDirectory()).path}/kept')),
  );
  // Reads the phone before its first pause, so the first frame already has the list.
  final ready = store.start();
  runApp(OpenlyApp(store: store, navigatorKey: _navigator));
  // The screen has to exist before a tapped notification can open a page on it.
  await WidgetsBinding.instance.endOfFrame;
  World.load(await rootBundle.loadString('assets/world.json'));
  await store.reminders.start((id) {
    _navigator.currentState?.push(MaterialPageRoute<void>(builder: (_) => DetailPage(id: id)));
  });
  await ready;
}

class OpenlyApp extends StatelessWidget {
  const OpenlyApp({super.key, required this.store, this.navigatorKey});
  final Store store;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) => StoreScope(
    store: store,
    child: Builder(
      builder: (context) => MaterialApp(
        title: 'Openly',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        locale: const Locale('az'),
        supportedLocales: const [Locale('az')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: StoreScope.of(context).themeMode,
        home: const Shell(),
      ),
    ),
  );
}
