import 'details.dart';

/// One opening, as stored in the `opportunities` table.
class Opportunity {
  const Opportunity({
    required this.id,
    required this.title,
    required this.program,
    required this.organizer,
    required this.kind,
    required this.country,
    required this.city,
    required this.isOnline,
    required this.interests,
    required this.deadline,
    required this.startDate,
    required this.endDate,
    required this.costs,
    required this.url,
    required this.description,
    required this.sendingOrg,
    required this.sendingOrgContact,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String program;
  final String organizer;

  /// A key of [kinds].
  final String kind;
  final String country;
  final String city;
  final bool isOnline;

  /// Keys of [topics]; admins can also save other words.
  final List<String> interests;

  /// Midnight of the last day, in local time.
  final DateTime deadline;
  final DateTime? startDate;
  final DateTime? endDate;

  /// full, partial, none or unknown.
  final String costs;
  final String url;
  final String description;
  final String sendingOrg;
  final String sendingOrgContact;
  final DateTime createdAt;

  bool get fullyFunded => costs == 'full';

  /// Takes applications all the time. The table can't do without a deadline, so these carry 2099-12-31
  /// (OPEN_ENDED in the site's src/app/util.ts).
  bool get alwaysOpen => deadline.year >= 2090;

  /// Volunteering at home: no trip, no visa.
  bool get atHome => country == home;
  static const home = 'Azərbaycan';

  /// "Roma, İtaliya", "Onlayn"
  String get place {
    if (isOnline) return 'Onlayn';
    return [city, country].where((s) => s.isNotEmpty).join(', ');
  }

  /// The age limits that the text names among its requirements.
  (int, int?)? get statedAges => agesIn(Details.of(description).requirements);

  /// Those, or the usual ones of the programme; the upper one can be missing.
  (int, int?)? get ages {
    if (statedAges case final stated?) return stated;
    if (program == 'European Solidarity Corps') return (18, 30);
    return switch (kind) {
      'youth_exchange' => (13, 30),
      'training' || 'seminar' => (18, null),
      _ => null,
    };
  }

  /// Null when the row has no usable id, title or deadline, so one bad row can't hide the rest.
  static Opportunity? fromJson(Map<String, dynamic> j) {
    String text(String key) => switch (j[key]) {
      final String s => s.trim(),
      _ => '',
    };
    final deadline = parseDay(j['deadline']);
    if (text('id').isEmpty || text('title').isEmpty || deadline == null) return null;
    return Opportunity(
      id: text('id'),
      title: text('title'),
      program: text('program'),
      organizer: text('organizer'),
      kind: kinds.containsKey(text('kind')) ? text('kind') : 'other',
      country: text('country'),
      city: text('city'),
      isOnline: j['is_online'] == true,
      interests: [if (j['interests'] case final List<dynamic> list) ...list.whereType<String>()],
      deadline: deadline,
      startDate: parseDay(j['start_date']),
      endDate: parseDay(j['end_date']),
      costs: costNames.containsKey(text('costs')) ? text('costs') : 'unknown',
      url: text('url'),
      description: text('description'),
      sendingOrg: text('sending_org'),
      sendingOrgContact: text('sending_org_contact'),
      createdAt: DateTime.tryParse(text('created_at')) ?? DateTime(2000),
    );
  }
}

/// "2026-12-26" as a local date.
DateTime? parseDay(Object? value) {
  if (value is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// An opening on the person's own list.
class SavedEntry {
  const SavedEntry({this.status = 'saved', this.note = '', this.checklist = const [], this.shareContact = false});

  /// A key of [statuses].
  final String status;
  final String note;

  /// Ids of the finished steps.
  final List<String> checklist;

  /// Others accepted to the same programme may see the person's name and e-mail.
  final bool shareContact;

  static SavedEntry fromJson(Map<String, dynamic> j) => SavedEntry(
    status: statuses.containsKey(j['status']) ? j['status'] as String : 'saved',
    note: switch (j['note']) {
      final String s => s,
      _ => '',
    },
    checklist: switch (j['checklist']) {
      final List<dynamic> l => l.whereType<String>().toList(),
      _ => const [],
    },
    shareContact: j['share_contact'] == true,
  );
}

// The same names as in the site's src/app/taxonomy.ts.

const kinds = {
  'youth_exchange': 'Gənclər mübadiləsi',
  'training': 'Təlim kursu',
  'volunteering': 'Könüllülük',
  'seminar': 'Seminar / konfrans',
  'online': 'Onlayn',
  'other': 'Digər',
};

const topics = {
  'environment': 'Ekologiya',
  'education': 'Təhsil',
  'human_rights': 'İnsan hüquqları',
  'culture_arts': 'Mədəniyyət və incəsənət',
  'sports': 'İdman',
  'digital': 'Rəqəmsal bacarıqlar',
  'inclusion': 'Sosial inklüziya',
  'health': 'Sağlamlıq',
  'entrepreneurship': 'Sahibkarlıq',
  'peace': 'Sülh və dialoq',
};

const costNames = {'full': 'Tam qarşılanır', 'partial': 'Qismən qarşılanır', 'none': 'Öz hesabına', 'unknown': 'Göstərilməyib, rəsmi səhifədə yoxla'};

const statuses = {'saved': 'Saxlanılıb', 'applied': 'Müraciət edilib', 'accepted': 'Qəbul olunub', 'rejected': 'İmtina'};

/// Official logos in assets/logos, by the programme name used in the data (src/lib/programs.ts).
/// Without one, the name is shown.
const _logos = {
  'Erasmus+': 'erasmus-plus',
  'SALTO-Youth': 'salto-youth',
  'European Solidarity Corps': 'european-solidarity-corps',
  'UN Volunteers': 'un-volunteers',
  'ASAN Könüllüləri': 'asan-volunteers',
  'European Youth Foundation': 'european-youth-foundation',
  'Azərbaycan Qızıl Aypara Cəmiyyəti': 'azerbaijan-red-crescent',
  'Qızıl Aypara': 'azerbaijan-red-crescent',
  'IFRC': 'ifrc',
  'UNICEF': 'unicef',
  'EU4Environment': 'eu4environment',
  'Eastern Partnership': 'european-union',
  'EU NEIGHBOURS east': 'european-union',
  'St. Gallen Symposium': 'st-gallen-symposium',
  'Hansen Leadership Institute': 'hansen-leadership-institute',
  'Hamburg Sustainability Conference': 'hamburg-sustainability-conference',
  'Melton Foundation': 'melton-foundation',
  'EPFL': 'epfl',
  'JINR': 'jinr',
  'Gənc DOST': 'konullu-dost',
  'İnklüziv DOST': 'konullu-dost',
  'DigiDOST': 'konullu-dost',
  'TeleDOST': 'konullu-dost',
  'Vergi könüllüləri': 'state-tax-service',
  'Naxçıvan vergi könüllüləri': 'state-tax-service',
  'Könüllü gömrükçü': 'state-customs-committee',
  'Ədliyyə Könüllüləri': 'ministry-of-justice-az',
  'IDEA Könüllüləri': 'idea',
  'Könüllü TƏBİB': 'tabib',
  'TTKF Könüllü Proqramı': 'student-loan-fund',
  'ASAN TTKF könüllüləri': 'student-loan-fund',
  'YARAT Könüllüləri': 'yarat',
  'AFFA Könüllüləri': 'affa',
  'Formula 1 könüllüləri': 'azerbaijan-grand-prix',
  'Formula 1 marşalları': 'azerbaijan-grand-prix',
  'Bakı Zooloji Parkı könüllüləri': 'baku-zoo',
  'Gimnastika könüllüləri': 'azerbaijan-gymnastics',
  'Gənclər və İdman Nazirliyi könüllüləri': 'ministry-of-youth-az',
  'Metro könüllüləri': 'baku-metro',
};

String? programLogo(String program) {
  final file = _logos[program];
  return file == null ? null : 'assets/logos/$file.png';
}
