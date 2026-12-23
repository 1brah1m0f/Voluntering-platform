import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend.dart';
import 'config.dart';
import 'reminders.dart';
import 'store.dart';
import 'theme.dart';
import 'ui/detail_page.dart';
import 'ui/home_page.dart';

final _navigator = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
    throw StateError('Build with --dart-define-from-file=.env (see mobile/README.md)');
  }
  final store = Store(
    backend: await SupabaseBackend.start(),
    reminders: PhoneReminders(),
    prefs: await SharedPreferences.getInstance(),
  );
  runApp(OpenlyApp(store: store, navigatorKey: _navigator));
  // Reads the phone first, so an opening from a tapped notification is found even offline.
  final ready = store.start();
  // The screen has to exist before a tapped notification can open a page on it.
  await WidgetsBinding.instance.endOfFrame;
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
        home: const HomePage(),
      ),
    ),
  );
}
