import 'model.dart';

String _text(Object? v) => v is String ? v.trim() : '';
List<String> _texts(Object? v) => v is List ? v.whereType<String>().toList() : const [];
Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};

/// The person's row in `profiles`.
class Profile {
  Profile(this.row) : prefs = _map(row['prefs']), studentPrefs = StudentPrefs(_map(row['student_prefs']));
  final Map<String, dynamic> row;

  /// Everything the person told about themselves for better matches. Keys as in the site's UserPrefs.
  final Map<String, dynamic> prefs;
  final StudentPrefs studentPrefs;

  String get email => _text(row['email']);
  String get fullName => _text(row['full_name']);
  String get firstName => fullName.split(RegExp(r'\s+')).first;
  String get headline => _text(row['headline']);
  String get about => _text(row['about']);
  String get country => _text(row['country']);
  String get avatarUrl => _text(row['avatar_url']);
  List<String> get interests => _texts(row['interests']);
  List<String> get roadmap => _texts(row['roadmap']);
  bool get student => row['account_type'] == 'student';
  bool get admin => row['is_admin'] == true;
  bool get digestOff => row['digest_opt_out'] == true;
  bool get remindersOff => row['reminders_opt_out'] == true;

  int? get birthYear => switch (prefs['birth_year']) {
    final num y => y.toInt(),
    _ => null,
  };
  String get occupation => _text(prefs['occupation']);
  String get school => _text(prefs['school']);
  String get field => _text(prefs['field']);
  String get linkedin => _text(prefs['linkedin']);
  List<String> get skills => _texts(prefs['skills']);
  List<String> get wantedKinds => _texts(prefs['kinds']);
  List<String> get destinations => _texts(prefs['destinations']);
  bool get fundedOnly => prefs['funded_only'] == true;
  bool get passport => prefs['passport'] == true;

  /// short, long or any
  String get duration => _text(prefs['duration']);
  List<({String name, String level})> get languages => [
    if (prefs['languages'] case final List<dynamic> list)
      for (final l in list)
        if (l case {'name': final String name, 'level': final String level}) (name: name, level: level),
  ];
  List<Experience> get experiences => [
    if (prefs['experiences'] case final List<dynamic> list)
      for (final e in list)
        if (e is Map && _text(e['title']).isNotEmpty)
          Experience(
            _text(e['title']),
            org: _text(e['org']),
            country: _text(e['country']),
            year: switch (e['year']) {
              final num y => y.toInt(),
              _ => null,
            },
          ),
  ];

  /// What is still missing, by name.
  List<String> get missing => [
    if (avatarUrl.isEmpty) 'şəkil',
    if (interests.isEmpty) 'maraqlar',
    if (country.isEmpty) 'ölkə',
    if (headline.isEmpty) 'qısa təqdimat',
    if (about.isEmpty) 'haqqında',
    if (occupation.isEmpty) 'təhsil və ya iş',
    if (languages.isEmpty) 'dillər',
  ];
  int get percent => ((7 - missing.length) / 7 * 100).round();
}

class Experience {
  const Experience(this.title, {this.org = '', this.country = '', this.year});
  final String title;
  final String org;
  final String country;
  final int? year;

  Map<String, dynamic> toJson() => {'title': title, if (org.isNotEmpty) 'org': org, if (country.isNotEmpty) 'country': country, 'year': ?year};
}

const occupations = {'school': 'Məktəbliyəm', 'student': 'Tələbəyəm', 'graduate': 'Məzunam', 'working': 'İşləyirəm', 'other': 'Digər'};

const languageLevels = {'A1': 'A1', 'A2': 'A2', 'B1': 'B1', 'B2': 'B2', 'C1': 'C1', 'C2': 'C2', 'native': 'Ana dili'};

/// "Mənim planım" of the student section.
class StudentPrefs {
  const StudentPrefs(this.row);
  final Map<String, dynamic> row;
  String? get level => _text(row['level']).isEmpty ? null : _text(row['level']);
  String? get field => _text(row['field']).isEmpty ? null : _text(row['field']);
  double get ielts => switch (row['ielts']) {
    final num n => n.toDouble(),
    _ => 0,
  };
  int get budget => switch (row['budget']) {
    final num n => n.toInt(),
    _ => 0,
  };
  bool get any => level != null || field != null || ielts > 0 || budget > 0;
}

class Note {
  Note(Map<String, dynamic> row)
    : id = _text(row['id']),
      body = _text(row['body']),
      color = _text(row['color']),
      pinned = row['pinned'] == true,
      updatedAt = DateTime.tryParse(_text(row['updated_at']))?.toLocal() ?? DateTime(2000);
  final String id;
  final String body;
  final String color;
  final bool pinned;
  final DateTime updatedAt;
}

class SavedSearch {
  SavedSearch(Map<String, dynamic> row)
    : id = _text(row['id']),
      name = _text(row['name']),
      params = _text(row['params']),
      seenAt = DateTime.tryParse(_text(row['last_seen_at'])) ?? DateTime(2000);
  final String id;
  final String name;

  /// Filters in the form of the site's address, such as "kind=training&country=Almaniya".
  final String params;
  final DateTime seenAt;
}

class Letter {
  Letter(Map<String, dynamic> row)
    : content = row['content'] is String ? row['content'] as String : '',
      updatedAt = DateTime.tryParse(_text(row['updated_at']))?.toLocal() ?? DateTime(2000);
  final String content;
  final DateTime updatedAt;
}

// ---- What the site calculates from these (src/app/match.ts, personal.ts, checklist.ts) ----

/// Whether the usual age limits fit; null when they or the year of birth are unknown.
AgeFit? ageFit(Opportunity o, int? birthYear) {
  final range = o.ages;
  if (birthYear == null || range == null) return null;
  // The difference of years can be one more than the real age, so the upper limit gets a year of slack.
  final age = (o.startDate ?? o.deadline).year - birthYear;
  if (age < range.$1) return AgeFit.young;
  if (range.$2 case final max? when age > max + 1) return AgeFit.old;
  return AgeFit.ok;
}

enum AgeFit { ok, young, old }

/// How well an opening fits the person, 0–100, and why.
({int score, List<String> reasons}) matchScore(Opportunity o, Profile p) {
  final reasons = <String>[];
  var score = 0;
  if (p.interests.isNotEmpty && o.interests.isNotEmpty) {
    final shared = o.interests.where(p.interests.contains).length;
    final most = o.interests.length < p.interests.length ? o.interests.length : p.interests.length;
    score += (50 * shared / most).round();
    if (shared > 0) reasons.add('maraqların');
  } else {
    score += 25;
  }
  if (o.costs == 'full') {
    score += 20;
    reasons.add('xərclər qarşılanır');
  } else if (o.costs == 'partial') {
    score += 10;
    reasons.add('xərclər qismən qarşılanır');
  }
  if (p.fundedOnly && !o.fullyFunded) score -= 20;
  if (o.isOnline) {
    score += 10;
    reasons.add('onlayn');
  } else if (p.country.isNotEmpty && o.country == p.country) {
    score += 10;
    reasons.add('yaşadığın ölkə');
  }
  if (p.wantedKinds.contains(o.kind)) {
    score += 12;
    reasons.add('seçdiyin növ');
  }
  if (!o.isOnline && p.destinations.contains(o.country)) {
    score += 8;
    reasons.add('getmək istədiyin ölkə');
  }
  final (start, end) = (o.startDate, o.endDate);
  if (start != null && end != null && const {'short', 'long'}.contains(p.duration)) {
    final days = end.difference(start).inHours ~/ 24 + 1;
    if ((days > 25) != (p.duration == 'long')) score -= 10;
  }
  final age = ageFit(o, p.birthYear);
  if ((age == AgeFit.young || age == AgeFit.old) && score > 20) score = 20;
  return (score: score.clamp(0, 100), reasons: reasons);
}

List<Opportunity> sortByMatch(List<Opportunity> list, Map<String, ({int score, List<String> reasons})> matches) {
  int score(Opportunity o) => matches[o.id]?.score ?? 0;
  return [...list]..sort((a, b) => score(a) != score(b) ? score(b) - score(a) : a.deadline.compareTo(b.deadline));
}

/// From here on an opening counts as "fits you".
const goodMatch = 60;

/// Steps before applying, or, once accepted, before the trip. The ids are stored in `checklist`.
Map<String, String> checklistFor(Opportunity o, {required bool accepted}) {
  if (accepted) {
    return {
      'infopack': 'İnfo-paket oxunub, təşkilatçıya cavab verilib',
      if (!o.isOnline && o.country != 'Azərbaycan') ...{'visa': 'Viza üçün sənədlər verilib / viza alınıb', 'insurance': 'Səyahət sığortası alınıb'},
      if (!o.isOnline) 'tickets': 'Biletlər alınıb, qəbzlər saxlanılıb (geri ödəniş üçün)',
      if (const {'Erasmus+', 'European Solidarity Corps', 'SALTO-Youth'}.contains(o.program)) 'youthpass': 'Sonda Youthpass sertifikatı alınacaq',
    };
  }
  return {
    'cv': 'CV hazırdır',
    'letter': 'Motivasiya məktubu yazılıb',
    if (!o.isOnline) 'passport': 'Pasportun müddəti yoxlanılıb',
    if (o.kind == 'youth_exchange' || o.sendingOrg.isNotEmpty) 'sending_org': 'Göndərən təşkilatla əlaqə saxlanılıb',
    'form': 'Müraciət forması doldurulub',
  };
}

/// Countries of programmes the person was accepted to and of past experience abroad.
List<String> visitedCountries(Profile? p, Iterable<Opportunity> accepted) => {
  for (final o in accepted)
    if (!o.isOnline) o.country,
  for (final e in p?.experiences ?? const <Experience>[]) e.country,
}.where((c) => c.isNotEmpty && c != 'Azərbaycan').toList();

List<({String emoji, String name, String how, bool earned})> badges(Profile p, Iterable<SavedEntry> items, int countries) {
  final sent = items.where((i) => i.status != 'saved').length;
  bool any(String status) => items.any((i) => i.status == status);
  return [
    (emoji: '🔖', name: 'İlk addım', how: 'İlk fürsəti saxla', earned: items.isNotEmpty),
    (emoji: '🚀', name: 'Cəsarətli', how: 'İlk müraciəti et', earned: sent > 0),
    (emoji: '🔥', name: 'Qətiyyətli', how: '5 müraciət et', earned: sent >= 5),
    (emoji: '🎉', name: 'Qəbul olundum!', how: 'Bir proqrama qəbul ol', earned: any('accepted')),
    (emoji: '🌟', name: 'Tam profil', how: 'Profili 100% doldur', earned: p.percent >= 100),
    (emoji: '🗣️', name: 'Poliqlot', how: '3 və ya daha çox dil əlavə et', earned: p.languages.length >= 3),
    (emoji: '🧭', name: 'Səyyah', how: '3 ölkədə iştirak et', earned: countries >= 3),
    (emoji: '💪', name: 'Dözümlü', how: 'İmtinadan sonra davam et', earned: any('rejected') && sent >= 2),
  ];
}
