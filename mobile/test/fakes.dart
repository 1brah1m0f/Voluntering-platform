import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:openly/backend.dart';
import 'package:openly/main.dart';
import 'package:openly/model.dart';
import 'package:openly/reminders.dart';
import 'package:openly/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The day all tests happen on.
final today = DateTime(2026, 12, 23, 12);

Map<String, dynamic> row(
  String id,
  String title,
  String deadline, {
  String program = 'Erasmus+',
  String kind = 'training',
  String country = 'İtaliya',
  String city = 'Roma',
  bool online = false,
  String costs = 'full',
  List<String> interests = const ['education'],
  String description = '',
  String sendingOrg = '',
  String sendingOrgContact = '',
  String? start,
  String? end,
}) => {
  'id': id,
  'title': title,
  'program': program,
  'organizer': 'Openly test',
  'kind': kind,
  'country': country,
  'city': city,
  'is_online': online,
  'interests': interests,
  'deadline': deadline,
  'start_date': start,
  'end_date': end,
  'costs': costs,
  'url': 'https://example.org/$id',
  'description': description,
  'sending_org': sendingOrg,
  'sending_org_contact': sendingOrgContact,
  'published': true,
};

final sampleRows = [
  row(
    'a',
    'Rəqəmsal gənclər işi üzrə təlim kursu',
    '2026-12-26',
    interests: ['digital', 'education'],
    start: '2027-02-01',
    end: '2027-02-09',
    sendingOrg: 'Test təşkilatı',
    sendingOrgContact: 'info@example.org',
    description: 'Gənclərlə işləyənlər üçün doqquz günlük təlim. İştirakçılar rəqəmsal alətləri sınayır və öz layihələrini qurur.',
  ),
  row('b', 'Ekologiya üzrə gənclər mübadiləsi', '2026-12-26', program: 'SALTO-Youth', kind: 'youth_exchange', country: 'Gürcüstan', city: 'Tbilisi', interests: ['environment']),
  row('c', 'BMT Könüllüləri: tərcümə və redaktə', '2026-12-30', program: 'UN Volunteers', kind: 'online', country: '', city: '', online: true, costs: 'none', interests: ['human_rights']),
  row('d', 'Yay məktəbi üçün könüllü koordinator', '2027-01-20', program: 'Pivotal Research', kind: 'volunteering', country: 'Azərbaycan', city: 'Bakı', costs: 'unknown'),
  row('old', 'Keçən ayın seminarı', '2026-11-30', kind: 'seminar'),
];

class FakeBackend implements Backend {
  List<Map<String, dynamic>> rows = sampleRows;
  Map<String, SavedEntry> server = {};
  bool offline = false;

  /// What signUp answers.
  bool signedInAfterSignUp = false;
  final calls = <String>[];

  String? _user;
  final _auth = StreamController<void>.broadcast();

  @override
  String? get userId => _user;
  @override
  String get email => _user == null ? '' : 'aysel@example.com';
  @override
  String get fullName => _user == null ? '' : 'Aysel Məmmədova';
  @override
  Stream<void> get authChanges => _auth.stream;

  void switchUser(String? id) {
    _user = id;
    _auth.add(null);
  }

  void failGoogle() => _auth.addError(const AppError('Google ilə giriş tamamlanmadı. Yenidən cəhd et.'));

  Future<void> _call(String name) async {
    calls.add(name);
    if (offline) throw const AppError(offlineMessage);
  }

  @override
  Future<List<Map<String, dynamic>>> opportunities() async {
    await _call('list');
    // As it comes over the network.
    return (jsonDecode(jsonEncode(rows)) as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, SavedEntry>> savedEntries() async {
    await _call('saved');
    return {...server};
  }

  @override
  Future<void> save(String id) async {
    await _call('save $id');
    server.putIfAbsent(id, () => const SavedEntry());
  }

  @override
  Future<void> remove(String id) async {
    await _call('remove $id');
    server.remove(id);
  }

  @override
  Future<void> update(String id, SavedEntry entry) async {
    await _call('update $id');
    server[id] = entry;
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _call('signIn $email');
    if (password != 'dogru-sifre') throw const AppError('E-poçt və ya şifrə yanlışdır.');
    switchUser('u1');
  }

  @override
  Future<bool> signUp(String fullName, String email, String password) async {
    await _call('signUp $email');
    if (signedInAfterSignUp) switchUser('u1');
    return signedInAfterSignUp;
  }

  @override
  Future<void> signInWithGoogle() => _call('google');
  @override
  Future<void> sendPasswordReset(String email) => _call('reset $email');
  @override
  Future<void> signOut() async => switchUser(null);
}

class FakeReminders implements Reminders {
  List<Reminder> planned = const [];
  bool allowed = true;
  int asked = 0;

  @override
  Future<void> start(void Function(String id) onOpen) async {}
  @override
  Future<bool> allow() async {
    asked++;
    return allowed;
  }

  @override
  Future<void> plan(List<Reminder> reminders) async => planned = reminders;
}

class Setup {
  Setup(this.store, this.backend, this.reminders);
  final Store store;
  final FakeBackend backend;
  final FakeReminders reminders;
  Widget get app => OpenlyApp(store: store);
}

/// [kept] is what the phone remembers from before.
Future<Setup> setUpStore({FakeBackend? backend, Map<String, Object>? kept, bool start = true}) async {
  if (kept != null) SharedPreferences.setMockInitialValues(kept);
  final b = backend ?? FakeBackend();
  final reminders = FakeReminders();
  final store = Store(backend: b, reminders: reminders, prefs: await SharedPreferences.getInstance(), clock: () => today);
  if (start) await store.start();
  return Setup(store, b, reminders);
}
