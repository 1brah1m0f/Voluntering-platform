import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend.dart';
import 'dates.dart';
import 'model.dart';
import 'reminders.dart';

/// Everything the screens show: the openings, the person's list and the settings.
///
/// The last answer of the server is kept on the phone, so the app also opens without internet.
/// Without an account the list lives only on the phone; signing in moves it to the account.
class Store extends ChangeNotifier {
  Store({required this.backend, required this.reminders, required this._prefs, this._clock = DateTime.now});

  final Backend backend;
  final Reminders reminders;
  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  static const _listKey = 'opportunities';
  static const _listTimeKey = 'opportunities_at';
  static const _guest = 'guest';

  List<Opportunity> opportunities = const [];
  Map<String, SavedEntry> saved = const {};

  /// When [opportunities] came from the server.
  DateTime? loadedAt;
  bool loading = false;

  /// Why the last refresh failed; null after a good one.
  String? loadError;

  /// Why the last sign-in in the browser failed. The sign-in page shows it and clears it.
  String? signInError;

  StreamSubscription<void>? _auth;
  String? _savedFor;

  /// Counts the person's changes, so a list that was read before the last one is not used.
  int _changes = 0;
  Future<void> _planning = Future.value();

  DateTime get now => _clock();
  bool get signedIn => backend.userId != null;
  bool get remindersOn => _prefs.getBool('reminders') ?? true;

  /// Whether the phone was already asked to allow notifications.
  bool get remindersAsked => _prefs.getBool('reminders_asked') ?? false;

  ThemeMode get themeMode => ThemeMode.values.asNameMap()[_prefs.getString('theme')] ?? ThemeMode.system;

  Opportunity? find(String id) {
    for (final o in opportunities) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Shows what is on the phone at once, then asks the server.
  Future<void> start() async {
    _readList();
    _savedFor = backend.userId;
    saved = _readSaved(_savedFor);
    _auth = backend.authChanges.listen(
      (_) => _accountChanged(),
      onError: (Object e) {
        signInError = e is AppError ? e.message : null;
        notifyListeners();
      },
    );
    await refresh();
  }

  @override
  void dispose() {
    _auth?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      final rows = await backend.opportunities();
      opportunities = _parse(rows);
      loadedAt = now;
      loadError = null;
      await _prefs.setString(_listKey, jsonEncode(rows));
      await _prefs.setInt(_listTimeKey, loadedAt!.millisecondsSinceEpoch);
      await _loadSaved();
    } on AppError catch (e) {
      loadError = e.message;
    } finally {
      loading = false;
      notifyListeners();
      _plan();
    }
  }

  // ---- The person's list ----

  Future<void> save(String id) => _change(id, const SavedEntry(), () => backend.save(id));

  Future<void> remove(String id) => _change(id, null, () => backend.remove(id));

  Future<void> setStatus(String id, String status) => _update(id, saved[id]?.copyWith(status: status));

  Future<void> setNote(String id, String note) => _update(id, saved[id]?.copyWith(note: note));

  Future<void> _update(String id, SavedEntry? entry) async {
    if (entry == null) return;
    await _change(id, entry, () => backend.update(id, entry));
  }

  /// Shows the change at once and takes it back if the server refuses it.
  Future<void> _change(String id, SavedEntry? entry, Future<void> Function() send) async {
    final before = saved[id];
    final account = _savedFor;
    await _setSaved(id, entry);
    if (account == null) return;
    try {
      await send();
    } on AppError {
      if (account == _savedFor) await _setSaved(id, before);
      rethrow;
    }
  }

  Future<void> _setSaved(String id, SavedEntry? entry) async {
    _changes++;
    final next = {...saved};
    if (entry == null) {
      next.remove(id);
    } else {
      next[id] = entry;
    }
    saved = next;
    notifyListeners();
    _plan();
    await _writeSaved(_savedFor, saved);
  }

  Future<void> _accountChanged() async {
    if (backend.userId == _savedFor) return;
    final previous = _savedFor;
    _savedFor = backend.userId;
    if (previous != null) await _prefs.remove(_savedKey(previous));
    saved = _readSaved(_savedFor);
    notifyListeners();
    _plan();
    try {
      await _loadSaved();
    } on AppError catch (e) {
      loadError = e.message;
    }
    notifyListeners();
    _plan();
  }

  /// The account's list from the server. Whatever was saved before signing in is added to it.
  Future<void> _loadSaved() async {
    final account = _savedFor;
    if (account == null) return;
    final changes = _changes;
    final fromServer = await backend.savedEntries();
    final guest = _readSaved(null);
    for (final MapEntry(key: id, value: entry) in guest.entries) {
      // Openings that no longer exist can't be saved.
      if (fromServer.containsKey(id) || find(id) == null) continue;
      await backend.save(id);
      if (entry.status != 'saved' || entry.note.isNotEmpty) await backend.update(id, entry);
      fromServer[id] = entry;
    }
    if (account != _savedFor) return;
    if (opportunities.isNotEmpty) await _prefs.remove(_savedKey(null));
    if (changes != _changes) return;
    saved = fromServer;
    await _writeSaved(account, saved);
  }

  // ---- Settings ----

  Future<void> setTheme(ThemeMode mode) async {
    await _prefs.setString('theme', mode.name);
    notifyListeners();
  }

  /// False when the phone doesn't allow notifications.
  Future<bool> setReminders(bool on) async {
    if (on && !await askForReminders()) return false;
    await _prefs.setBool('reminders', on);
    notifyListeners();
    _plan();
    return true;
  }

  Future<bool> askForReminders() async {
    await _prefs.setBool('reminders_asked', true);
    return reminders.allow();
  }

  /// Reminds only of what the person still has to apply to.
  void _plan() {
    final list = !remindersOn
        ? const <Opportunity>[]
        : opportunities.where((o) => saved[o.id]?.status == 'saved' && daysUntil(o.deadline, now) >= 0);
    final plan = planReminders(list, now);
    // One after another, so two quick changes can't mix.
    _planning = _planning.then((_) => reminders.plan(plan)).catchError((Object e) {
      debugPrint('Reminders were not planned: $e');
    });
  }

  // ---- Kept on the phone ----

  static List<Opportunity> _parse(List<Map<String, dynamic>> rows) => [for (final row in rows) ?Opportunity.fromJson(row)];

  void _readList() {
    final text = _prefs.getString(_listKey);
    final at = _prefs.getInt(_listTimeKey);
    if (text == null || at == null) return;
    try {
      opportunities = _parse((jsonDecode(text) as List).cast<Map<String, dynamic>>());
      loadedAt = DateTime.fromMillisecondsSinceEpoch(at);
    } on FormatException {
      // Unreadable: the refresh that follows brings a new one.
    }
  }

  static String _savedKey(String? account) => 'saved_${account ?? _guest}';

  Map<String, SavedEntry> _readSaved(String? account) {
    final text = _prefs.getString(_savedKey(account));
    if (text == null) return {};
    try {
      return (jsonDecode(text) as Map<String, dynamic>).map(
        (id, entry) => MapEntry(id, SavedEntry.fromJson(entry as Map<String, dynamic>)),
      );
    } on FormatException {
      return {};
    }
  }

  Future<void> _writeSaved(String? account, Map<String, SavedEntry> entries) =>
      _prefs.setString(_savedKey(account), jsonEncode(entries.map((id, e) => MapEntry(id, e.toJson()))));
}

/// Gives the [Store] to the screens and rebuilds them when it changes.
class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);

  static Store of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// For button handlers: doesn't rebuild the caller.
  static Store read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
