import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:material_ui/material_ui.dart';
import 'package:openly/data/backend.dart';
import 'package:openly/data/content.dart';
import 'package:openly/data/documents.dart';
import 'package:openly/data/local.dart';
import 'package:openly/data/phone.dart';
import 'package:openly/data/reminders.dart';
import 'package:openly/data/section.dart';
import 'package:openly/data/store.dart';
import 'package:openly/data/world.dart';
import 'package:openly/main.dart';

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
  row(
    'b',
    'Ekologiya üzrə gənclər mübadiləsi',
    '2026-12-26',
    program: 'SALTO-Youth',
    kind: 'youth_exchange',
    country: 'Gürcüstan',
    city: 'Tbilisi',
    interests: ['environment'],
  ),
  row(
    'c',
    'BMT Könüllüləri: tərcümə və redaktə',
    '2026-12-30',
    program: 'UN Volunteers',
    kind: 'online',
    country: '',
    city: '',
    online: true,
    costs: 'none',
    interests: ['human_rights'],
  ),
  row(
    'd',
    'Yay məktəbi üçün könüllü koordinator',
    '2027-01-20',
    program: 'Pivotal Research',
    kind: 'volunteering',
    country: 'Azərbaycan',
    city: 'Bakı',
    costs: 'unknown',
  ),
  row('old', 'Keçən ayın seminarı', '2026-11-30', kind: 'seminar'),
];

/// A local programme, written by scraper/local_programs.py: no deadline, and lists in its text.
final alwaysOpenRow = row(
  'local',
  'Nümunə könüllüsü ol',
  '2099-12-31',
  program: 'Nümunə Könüllüləri',
  kind: 'volunteering',
  country: 'Azərbaycan',
  city: 'Bakı',
  costs: 'unknown',
  interests: ['environment'],
  description:
      'Könüllülər parklarda ağac əkir.\n\n'
      'Minimum şərtlər:\n• 14–35 yaş\n• Azərbaycan vətəndaşı\n\n'
      'Sənədlər:\n• CV\n\n'
      'Seçim mərhələləri:\n1. Onlayn forma\n2. Müsahibə\n\n'
      'Məlumat 24 dekabr 2026 tarixində yoxlanılıb.',
);

class FakeBackend implements Backend {
  FakeBackend({List<Map<String, dynamic>>? openings}) {
    tables[Section.opportunities] = openings ?? sampleRows;
  }

  /// The server's rows.
  final tables = <Section, List<Map<String, dynamic>>>{};
  bool offline = false;

  /// Sections the server refuses to change.
  final refused = <Section>{};

  /// What signUp answers.
  bool signedInAfterSignUp = false;
  final calls = <String>[];

  /// Answers of the assistant by action.
  final answers = <String, Map<String, dynamic>>{};
  final asks = <Map<String, dynamic>>[];
  AppError? aiError;

  String? _user;
  final _auth = StreamController<void>.broadcast();

  @override
  String? get userId => _user;
  @override
  String get email => _user == null ? '' : 'aysel@example.com';
  @override
  Stream<void> get authChanges => _auth.stream;

  /// Signs in before the app starts, or without the app's own page.
  void switchUser(String? id, {Map<String, dynamic> profile = const {}}) {
    _user = id;
    if (id != null) {
      tables[Section.profile] = [
        {
          'id': id,
          'email': 'aysel@example.com',
          'full_name': 'Aysel Məmmədova',
          'account_type': 'regular',
          'interests': <String>[],
          'prefs': <String, dynamic>{},
          ...profile,
        },
      ];
    }
    _auth.add(null);
  }

  void failGoogle() => _auth.addError(const AppError('Google ilə giriş tamamlanmadı. Yenidən cəhd et.'));

  void _call(String name) {
    calls.add(name);
    if (offline) throw offlineError;
  }

  @override
  Future<List<Map<String, dynamic>>> rows(Section section) async {
    _call('rows ${section.name}');
    // As it comes over the network.
    return (jsonDecode(jsonEncode(tables[section] ?? const [])) as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<void> send(Change change) async {
    _call('${change.action} ${change.section.name} ${change.id}');
    if (refused.contains(change.section)) throw const AppError('Qəbul olunmadı');
    final copy = Change.fromJson((jsonDecode(jsonEncode(change)) as Map).cast());
    tables[change.section] = copy.applyTo(tables[change.section] ?? const [], today);
  }

  Map<String, dynamic>? row(Section section, String id) => (tables[section] ?? const []).where((r) => r[section.key] == id).firstOrNull;

  @override
  Future<void> signIn(String email, String password) async {
    _call('signIn $email');
    if (password != 'dogru-sifre') throw const AppError('E-poçt və ya şifrə yanlışdır.');
    switchUser('u1');
  }

  @override
  Future<bool> signUp(String fullName, String email, String password) async {
    _call('signUp $email');
    if (signedInAfterSignUp) switchUser('u1');
    return signedInAfterSignUp;
  }

  @override
  Future<void> signInWithGoogle() async => _call('google');
  @override
  Future<void> sendPasswordReset(String email) async => _call('reset $email');
  @override
  Future<void> changePassword(String password) async => _call('password');
  @override
  Future<void> signOut() async => switchUser(null);
  @override
  Future<void> deleteAccount() async {
    _call('delete account');
    tables.removeWhere((section, _) => section.needsAccount);
  }

  @override
  Future<void> setPhoto(Uint8List? jpeg) async => _call('photo');

  @override
  Future<Map<String, dynamic>> ai(Map<String, dynamic> request) async {
    _call('ai ${request['action']}');
    if (aiError case final error?) throw error;
    asks.add(request);
    if (request['action'] == 'status') return {'configured': true, 'limit': 10, 'remaining': 7};
    return {'result': answers[request['action']] ?? const <String, dynamic>{}, 'remaining': 6};
  }

  final asked = <Map<String, dynamic>>[];

  @override
  Future<List<Map<String, dynamic>>> questions(String scope) async {
    _call('questions');
    return [
      for (final q in asked)
        if (q['scope'] == scope) q,
    ];
  }

  @override
  Future<void> ask(String scope, String title, String body) async {
    _call('ask');
    asked.add({
      'id': 'q${asked.length}',
      'scope': scope,
      'title': title,
      'body': body,
      'author_name': 'Aysel',
      'created_at': '2026-12-20T10:00:00Z',
      'answers': <Object>[],
      'stars': 0,
      'starred': false,
    });
  }

  @override
  Future<void> answer(String questionId, String body) async => _call('answer');
  @override
  Future<void> star(String questionId, bool on) async => _call('star');
  @override
  Future<List<Map<String, dynamic>>> peers(String opportunityId) async => const [];

  final members = <Map<String, dynamic>>[
    {
      'id': 'm1',
      'display_name': 'Leyla Əliyeva',
      'bio': 'Ekologiya könüllüsü',
      'avatar_url': '',
      'kind': 'volunteer',
      'followers_count': 3,
      'following_count': 1,
      'is_following': false,
    },
    {
      'id': 'm2',
      'display_name': 'Yaşıl Gələcək',
      'bio': '',
      'avatar_url': '',
      'kind': 'organization',
      'followers_count': 12,
      'following_count': 0,
      'is_following': true,
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> community({String search = '', String? kind, String? relation, String? personId, int offset = 0}) async {
    _call('community');
    return [
      for (final m in members)
        if ('${m['display_name']}'.toLowerCase().contains(search.toLowerCase()) && (kind == null || m['kind'] == kind)) m,
    ];
  }

  @override
  Future<Map<String, dynamic>?> member(String id) async => members.where((m) => m['id'] == id).firstOrNull;
  @override
  Future<void> follow(String id, bool on) async => _call('follow $id $on');
  @override
  Future<void> publishMember(Map<String, dynamic> values) async {
    _call('publish');
    members.add({'id': _user, 'followers_count': 0, 'following_count': 0, 'is_following': false, ...values});
  }

  @override
  Future<void> removeMember() async => _call('remove member');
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

class FakePhone implements Phone {
  Map<String, Object>? watching;
  final viewed = <String>[];

  @override
  Future<void> watch(Map<String, Object>? settings) async => watching = settings;
  @override
  Future<void> start(void Function(String id) open) async {}
  @override
  Future<void> documentsChanged() async {}
  @override
  Future<bool> view(String name) async {
    viewed.add(name);
    return true;
  }
}

class Setup {
  Setup(this.store, this.backend, this.reminders, this.phone);
  final FakePhone phone;
  final Store store;
  final FakeBackend backend;
  final FakeReminders reminders;
  Widget get app => OpenlyApp(store: store);
}

/// [phone] is what the phone remembers from before.
Future<Setup> setUpStore({FakeBackend? backend, LocalStore? phone, bool start = true}) async {
  Content.load(File('assets/content.json').readAsStringSync());
  if (World.loaded.value == null) World.load(File('assets/world.json').readAsStringSync());
  final b = backend ?? FakeBackend();
  final reminders = FakeReminders();
  final kept = phone ?? MemoryStore();
  final fake = FakePhone();
  final files = Directory.systemTemp.createTempSync('documents');
  addTearDown(() => files.deleteSync(recursive: true));
  final store = Store(backend: b, reminders: reminders, phone: fake, shelf: Shelf(files, kept), local: kept, clock: () => today);
  if (start) await store.start();
  return Setup(store, b, reminders, fake);
}
