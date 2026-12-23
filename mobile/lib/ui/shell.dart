import 'package:material_ui/material_ui.dart';

import '../data/filters.dart';
import '../data/store.dart';
import '../theme.dart';
import 'list_page.dart';
import 'menu_page.dart';
import 'saved_page.dart';
import 'student/student_page.dart';
import 'today_page.dart';

/// The four tabs. Each keeps its place while another one is open.
class Shell extends StatefulWidget {
  const Shell({super.key});

  static const today = 0;
  static const list = 1;
  static const saved = 2;
  static const menu = 3;

  /// Leaves the open pages and shows a tab.
  static void open(BuildContext context, int tab, {Filters? filters}) {
    final store = StoreScope.read(context);
    if (filters != null) store.setFilters(filters);
    store.openTab(tab);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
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
    if (store.loadError != null || store.waiting > 0 || at == null || store.now.difference(at) > const Duration(minutes: 30)) store.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final tab = store.tab;
    return PopScope(
      // The back gesture goes to the first tab before it leaves the app.
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) store.openTab(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: tab,
          children: [
            // Student accounts start with studying abroad, as on the site.
            if (store.student) const StudentPage() else const TodayPage(),
            const ListPage(),
            const SavedPage(),
            const MenuPage(),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.look.line)),
          ),
          child: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: store.openTab,
            destinations: [
              if (store.student)
                const NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school_rounded), label: 'Tələbə')
              else
                const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Ana səhifə'),
              const NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore_rounded), label: 'Fürsətlər'),
              const NavigationDestination(icon: Icon(Icons.bookmark_border_rounded), selectedIcon: Icon(Icons.bookmark_rounded), label: 'Siyahım'),
              const NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'Menyu'),
            ],
          ),
        ),
      ),
    );
  }
}
