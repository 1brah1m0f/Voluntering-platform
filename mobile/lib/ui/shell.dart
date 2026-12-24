import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/filters.dart';
import '../data/store.dart';
import '../theme.dart';
import 'chat_page.dart';
import 'list_page.dart';
import 'menu_page.dart';
import 'saved_page.dart';
import 'today_page.dart';

/// The five tabs. Each keeps its place while another one is open.
class Shell extends StatefulWidget {
  const Shell({super.key});

  static const today = 0;
  static const list = 1;
  static const chat = 2;
  static const saved = 3;
  static const menu = 4;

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
  Timer? _again;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refreshIfOld);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _again?.cancel();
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
    // Opened for the first time without internet: there is nothing to show, so it keeps trying.
    if (store.opportunities.isEmpty && store.loadError != null && !store.loading) {
      _again ??= Timer(const Duration(seconds: 8), () {
        _again = null;
        store.refresh();
      });
    }
    return PopScope(
      // The back gesture goes to the first tab before it leaves the app.
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) store.openTab(0);
      },
      child: Scaffold(
        body: IndexedStack(index: tab, children: const [TodayPage(), ListPage(), ChatPage(), SavedPage(), MenuPage()]),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.look.line)),
          ),
          child: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: store.openTab,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Ana səhifə'),
              NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore_rounded), label: 'Fürsətlər'),
              NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome_rounded), label: 'AI çat'),
              NavigationDestination(icon: Icon(Icons.bookmark_border_rounded), selectedIcon: Icon(Icons.bookmark_rounded), label: 'Siyahım'),
              NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'Menyu'),
            ],
          ),
        ),
      ),
    );
  }
}
