import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'backend.dart';
import 'dates.dart';
import 'filters.dart';
import 'local.dart';
import 'model.dart';
import 'person.dart';
import 'reminders.dart';
import 'section.dart';
import 'student.dart';

/// Everything the screens show.
///
/// The phone keeps a copy of each section, so all of it opens without internet. A change is shown
/// and kept at once; when the server can't be reached it waits in a queue and is sent later.
/// Without an account the list, notes and letters live only on the phone, and signing in moves
/// them to the account.
class Store extends ChangeNotifier {
  Store({required this.backend, required this.reminders, required this._local, this._clock = DateTime.now});

  final Backend backend;
  final Reminders reminders;
  final LocalStore _local;
  final DateTime Function() _clock;

  static const _guest = 'guest';
  static const _public = 'public';

  final _rows = <Section, List<Map<String, dynamic>>>{};

  /// Made from [_rows] when first asked for.
  final _parsed = <String, Object>{};

  /// When the openings came from the server.
  DateTime? loadedAt;
  bool loading = false;

  /// Why the last refresh failed; null after a good one.
  String? loadError;

  /// Why the last sign-in in the browser failed. The sign-in page shows it and clears it.
  String? signInError;

  /// The next account that signs in was opened as a student account.
  bool claimStudent = false;

  /// The open tab of the first screen, and the filters of the list, so other pages can lead to them.
  int tab = 0;
  Filters filters = const Filters();

  void openTab(int index) {
    tab = index;
    notifyListeners();
  }

  void setFilters(Filters f) {
    filters = f;
    notifyListeners();
  }

  StreamSubscription<void>? _auth;
  String? _account;
  Timer? _retry;

  /// Counts the person's changes, so a list that was read before the last one is not used.
  int _changes = 0;
  List<_Waiting> _queue = [];
  Future<void>? _sending;
  Future<void> _planning = Future.value();

  DateTime get now => _clock();
  bool get signedIn => _account != null;
  String? get userId => _account;

  /// Changes that still wait for the internet.
  int get waiting => _queue.length;

  T _parse<T extends Object>(String name, T Function() make) => (_parsed[name] ??= make()) as T;
  List<Map<String, dynamic>> _all(Section s) => _rows[s] ?? const [];
  Map<String, T> _byId<T>(Section s, T Function(Map<String, dynamic>) make) => {for (final r in _all(s)) r[s.key] as String: make(r)};

  List<Opportunity> get opportunities => _parse('opportunities', () => [for (final r in _all(Section.opportunities)) ?Opportunity.fromJson(r)]);
  Map<String, Opportunity> get _opportunityById => _parse('byId', () => {for (final o in opportunities) o.id: o});
  Opportunity? find(String id) => _opportunityById[id];
  bool isOpen(Opportunity o) => daysUntil(o.deadline, now) >= 0;

  Map<String, SavedEntry> get saved => _parse('saved', () => _byId(Section.saved, SavedEntry.fromJson));
  Profile? get profile => _all(Section.profile).isEmpty ? null : _parse('profile', () => Profile(_all(Section.profile).first));

  /// Pinned first, then the newest.
  List<Note> get notes => _parse(
    'notes',
    () => [for (final r in _all(Section.notes)) Note(r)]..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.updatedAt.compareTo(a.updatedAt)),
  );
  List<SavedSearch> get searches => _parse('searches', () => [for (final r in _all(Section.searches)) SavedSearch(r)]);
  Letter? letter(String id) => _parse('letters', () => _byId(Section.letters, Letter.new))[id];

  bool get student => profile?.student ?? false;
  bool get canStudent => student || (profile?.admin ?? false);
  List<Scholarship> get scholarships => _parse('scholarships', () => [for (final r in _all(Section.scholarships)) Scholarship(r)]);
  List<University> get universities => _parse('universities', () => [for (final r in _all(Section.universities)) University(r)]);
  Map<String, String> get shortlist => _parse('shortlist', () => _byId(Section.shortlist, _status));
  Map<String, String> get savedScholarships => _parse('savedScholarships', () => _byId(Section.savedScholarships, _status));
  static String _status(Map<String, dynamic> r) => studentStatuses.containsKey(r['status']) ? r['status'] as String : 'planning';

  /// How well each opening fits; empty without an account.
  Map<String, ({int score, List<String> reasons})> get matches =>
      _parse('matches', () => profile == null ? const {} : {for (final o in opportunities) o.id: matchScore(o, profile!)});

  // ---- Loading ----

  /// Shows what is on the phone at once, then asks the server.
  Future<void> start() async {
    _account = backend.userId;
    _readAll();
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
    _retry?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      _set(Section.opportunities, await backend.rows(Section.opportunities));
      loadedAt = now;
      _local.write('$_public/loaded_at', loadedAt!.millisecondsSinceEpoch);
      await _loadMine();
      loadError = null;
    } on AppError catch (e) {
      loadError = e.message;
    } finally {
      loading = false;
      _shown();
    }
  }

  Future<void> _loadMine() async {
    final account = _account;
    if (account == null) return;
    await _send();
    // Rows from the server would hide the changes that still wait.
    if (_queue.isNotEmpty) throw offlineError;

    Future<void> load(Section s) async {
      final changes = _changes;
      try {
        final rows = await backend.rows(s);
        if (account == _account && changes == _changes) _set(s, rows);
      } on AppError catch (e) {
        if (e.offline) rethrow;
        // One table that can't be read doesn't stop the others.
        debugPrint('${s.table}: $e');
      }
    }

    await Future.wait([
      for (final s in Section.values)
        if (s.needsAccount && !s.studentOnly) load(s),
    ]);
    if (account == _account) _moveGuestRows();
    if (canStudent) {
      await Future.wait([
        for (final s in Section.values)
          if (s.studentOnly) load(s),
      ]);
    }
  }

  Future<void> _accountChanged() async {
    if (backend.userId == _account) return;
    final before = _account;
    _account = backend.userId;
    // Unsent changes stay on the phone until the same person signs in again.
    if (before != null && _queue.isEmpty) _local.clear('$before/');
    _readAll();
    _shown();
    try {
      if (claimStudent && _account != null) {
        claimStudent = false;
        await backend.claimStudentAccount();
      }
      await _loadMine();
    } on AppError catch (e) {
      loadError = e.message;
    }
    _shown();
  }

  /// Adds to the account what was kept on the phone before signing in.
  void _moveGuestRows() {
    for (final s in Section.values.where((s) => s.forGuests)) {
      final rows = _read('$_guest/${s.name}');
      if (rows.isEmpty) continue;
      final known = {for (final r in _all(s)) r[s.key]};
      for (final row in rows) {
        final id = row[s.key] as String;
        // Openings that no longer exist can't be saved.
        if (known.contains(id) || (s != Section.notes && find(id) == null)) continue;
        final values = {
          for (final MapEntry(:key, :value) in row.entries)
            if (key != s.key && key != 'created_at' && key != 'updated_at') key: value,
        };
        unawaited(change(Change.insert(s, id, values)).catchError((Object e) => debugPrint('Not moved to the account: $e')));
      }
      _local.write('$_guest/${s.name}', const <Object>[]);
    }
  }

  /// Everything that follows from new data.
  void _shown() {
    notifyListeners();
    _plan();
  }

  void _set(Section s, List<Map<String, dynamic>> rows) {
    _rows[s] = rows;
    _parsed.clear();
    _local.write('${s.needsAccount ? _account ?? _guest : _public}/${s.name}', rows);
  }

  List<Map<String, dynamic>> _read(String key) => switch (_local.read(key)) {
    final List<dynamic> list => list.whereType<Map<String, dynamic>>().toList(),
    _ => const [],
  };

  void _readAll() {
    _parsed.clear();
    for (final s in Section.values) {
      _rows[s] = _read('${s.needsAccount ? _account ?? _guest : _public}/${s.name}');
    }
    _queue = [for (final c in _read('$_account/queue')) _Waiting(Change.fromJson(c))];
    if (_local.read('$_public/loaded_at') case final int at) loadedAt = DateTime.fromMillisecondsSinceEpoch(at);
  }

  /// Something the app shows but doesn't change offline, such as questions: the last answer is kept.
  Object? kept(String key) => _local.read('${_account ?? _guest}/page/$key');
  void keep(String key, Object? value) => _local.write('${_account ?? _guest}/page/$key', value);

  // ---- Changes ----

  /// Shows the change at once. Throws, and takes it back, only when the server refuses it.
  Future<void> change(Change c) async {
    _changes++;
    final before = _all(c.section);
    _set(c.section, c.applyTo(before, now));
    _shown();
    if (_account == null) return;
    final waiting = _Waiting(c);
    _queue.add(waiting);
    _writeQueue();
    final changes = _changes;
    await _send();
    if (waiting.refused case final error?) {
      // Later changes are built on this one, so then the server's rows are read again.
      if (changes == _changes) {
        _set(c.section, before);
        _shown();
      } else {
        unawaited(refresh());
      }
      throw error;
    }
  }

  Future<void> _send() async {
    while (_sending != null) {
      await _sending;
    }
    try {
      await (_sending = _sendAll());
    } finally {
      _sending = null;
    }
  }

  Future<void> _sendAll() async {
    final account = _account;
    while (_queue.isNotEmpty && account == _account) {
      final first = _queue.first;
      try {
        await backend.send(first.change);
      } on AppError catch (e) {
        if (e.offline) break;
        first.refused = e;
      }
      if (account != _account) return;
      _queue.remove(first);
      _writeQueue();
    }
    _retry?.cancel();
    if (_queue.isNotEmpty) _retry = Timer(const Duration(seconds: 30), () => unawaited(_send().then((_) => notifyListeners())));
  }

  void _writeQueue() => _local.write('$_account/queue', [for (final w in _queue) w.change.toJson()]);

  Future<void> save(String id) => change(Change.insert(Section.saved, id));
  Future<void> unsave(String id) => change(Change.delete(Section.saved, id));

  /// Sharing the contact was agreed to for one status, so a new one ends it.
  Future<void> setStatus(String id, String status) =>
      change(Change.update(Section.saved, id, {'status': status, if (saved[id]?.shareContact ?? false) 'share_contact': false}));

  Future<void> updateProfile(Map<String, dynamic> values) => change(Change.update(Section.profile, _account!, values));

  /// Null removes a value.
  Future<void> updatePrefs(Map<String, dynamic> values) => updateProfile({
    'prefs': {...?profile?.prefs, ...values}..removeWhere((_, v) => v == null),
  });

  Future<void> addNote(String body, String color) => change(Change.insert(Section.notes, newId(), {'body': body, 'color': color, 'pinned': false}));

  static final _random = Random.secure();

  /// A random UUID, so a row can be made before the server hears of it.
  static String newId() {
    final b = List.generate(16, (_) => _random.nextInt(256));
    b[6] = b[6] & 0x0f | 0x40;
    b[8] = b[8] & 0x3f | 0x80;
    final hex = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  // ---- Settings of this phone ----

  T _setting<T>(String name, T otherwise) => switch (_local.read('settings/$name')) {
    final T v => v,
    _ => otherwise,
  };

  ThemeMode get themeMode => ThemeMode.values.asNameMap()[_setting('theme', '')] ?? ThemeMode.system;
  void setTheme(ThemeMode mode) {
    _local.write('settings/theme', mode.name);
    notifyListeners();
  }

  bool get remindersOn => _setting('reminders', true);

  /// Whether the phone was already asked to allow notifications.
  bool get remindersAsked => _setting('reminders_asked', false);

  /// False when the phone doesn't allow notifications.
  Future<bool> setReminders(bool on) async {
    if (on && !await askForReminders()) return false;
    _local.write('settings/reminders', on);
    _shown();
    return true;
  }

  Future<bool> askForReminders() async {
    _local.write('settings/reminders_asked', true);
    return reminders.allow();
  }

  /// Reminds only of what the person still has to apply to.
  void _plan() {
    final list = remindersOn ? opportunities.where((o) => saved[o.id]?.status == 'saved' && isOpen(o)) : const <Opportunity>[];
    final plan = planReminders(list, now);
    // One after another, so two quick changes can't mix.
    _planning = _planning.then((_) => reminders.plan(plan)).catchError((Object e) {
      debugPrint('Reminders were not planned: $e');
    });
  }
}

class _Waiting {
  _Waiting(this.change);
  final Change change;
  AppError? refused;
}

/// Gives the [Store] to the screens and rebuilds them when it changes.
class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);

  static Store of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// For button handlers: doesn't rebuild the caller.
  static Store read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
