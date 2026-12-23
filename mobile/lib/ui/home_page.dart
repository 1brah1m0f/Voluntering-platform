import 'package:material_ui/material_ui.dart';

import '../store.dart';
import '../theme.dart';
import 'list_page.dart';
import 'profile_page.dart';
import 'saved_page.dart';

/// The three tabs. Each keeps its place while another one is open.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refreshIfOld);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _refreshIfOld() {
    final store = StoreScope.read(context);
    final at = store.loadedAt;
    if (store.loadError != null || at == null || store.now.difference(at) > const Duration(minutes: 30)) store.refresh();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // The back gesture goes to the first tab before it leaves the app.
    canPop: _tab == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _tab = 0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          const ListPage(),
          SavedPage(onBrowse: () => setState(() => _tab = 0)),
          const ProfilePage(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.look.line))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore_rounded), label: 'Fürsətlər'),
            NavigationDestination(icon: Icon(Icons.bookmark_border_rounded), selectedIcon: Icon(Icons.bookmark_rounded), label: 'Siyahım'),
            NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
          ],
        ),
      ),
    ),
  );
}
