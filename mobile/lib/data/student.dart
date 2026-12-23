import 'dates.dart';
import 'model.dart';
import 'person.dart';

String _text(Object? v) => v is String ? v.trim() : '';
List<String> _texts(Object? v) => v is List ? v.whereType<String>().toList() : const [];
int? _int(Object? v) => v is num ? v.round() : null;

const studentStatuses = {'planning': 'Planlaşdırılır', 'applied': 'Müraciət edilib', 'accepted': 'Qəbul olunub', 'rejected': 'İmtina'};
const covers = {
  'tuition': 'Təhsil haqqı',
  'stipend': 'Aylıq təqaüd',
  'housing': 'Yaşayış yeri',
  'flights': 'Aviabilet',
  'insurance': 'Sığorta',
  'language': 'Dil kursu',
};

class Scholarship {
  Scholarship(Map<String, dynamic> r)
    : id = _text(r['id']),
      name = _text(r['name']),
      provider = _text(r['provider']),
      country = _text(r['country']),
      levels = _texts(r['levels']),
      fields = _texts(r['fields']),
      coverage = _text(r['coverage']),
      covers = _texts(r['covers']),
      funding = _text(r['funding']),
      eligibility = _text(r['eligibility']),
      howToApply = _text(r['how_to_apply']),
      deadlineNote = _text(r['deadline_note']),
      url = _text(r['url']),
      sort = _int(r['sort']) ?? 0,
      deadline = parseDay(r['deadline']),
      opensMonth = _int(r['opens_month']),
      closesMonth = _int(r['closes_month']);
  final String id;
  final String name;
  final String provider;
  final String country;
  final List<String> levels;

  /// Empty: any field.
  final List<String> fields;
  final String coverage;
  final List<String> covers;

  /// full, partial or unknown ('').
  final String funding;
  final String eligibility;
  final String howToApply;
  final String deadlineNote;
  final String url;
  final int sort;
  final DateTime? deadline;
  final int? opensMonth;
  final int? closesMonth;
}

class University {
  University(Map<String, dynamic> r)
    : id = _text(r['id']),
      name = _text(r['name']),
      country = _text(r['country']),
      city = _text(r['city']),
      fields = _texts(r['fields']),
      levels = _texts(r['levels']),
      language = _text(r['language']),
      tuitionMin = _int(r['tuition_min_eur']),
      tuitionMax = _int(r['tuition_max_eur']),
      tuitionNote = _text(r['tuition_note']),
      living = _int(r['living_eur_month']),
      fee = _int(r['app_fee_eur']),
      feeNote = _text(r['app_fee_note']),
      minIelts = switch (r['min_ielts']) {
        final num n => n.toDouble(),
        _ => null,
      },
      exams = _text(r['exams']),
      requirements = _text(r['requirements']),
      deadlineNote = _text(r['deadline_note']),
      scholarshipsNote = _text(r['scholarships_note']),
      url = _text(r['url']),
      sort = _int(r['sort']) ?? 0,
      closesMonth = _int(r['closes_month']);
  final String id;
  final String name;
  final String country;
  final String city;
  final List<String> fields;
  final List<String> levels;
  final String language;
  final int? tuitionMin;
  final int? tuitionMax;
  final String tuitionNote;
  final int? living;

  /// 0: no fee; null: unknown.
  final int? fee;
  final String feeNote;
  final double? minIelts;
  final String exams;
  final String requirements;
  final String deadlineNote;
  final String scholarshipsNote;
  final String url;
  final int sort;
  final int? closesMonth;

  String get place => [city, country].where((s) => s.isNotEmpty).join(', ');

  /// Tuition and 12 months of living, in euros; null when tuition isn't known.
  ({int min, int max})? get yearlyCost {
    final low = tuitionMin ?? tuitionMax;
    final high = tuitionMax ?? tuitionMin;
    if (low == null || high == null) return null;
    final year = (living ?? 0) * 12;
    return (min: low + year, max: high + year);
  }
}

/// "9 500 €"
String euros(int n) => '${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ' ')} €';

String costText(({int min, int max})? cost) => switch (cost) {
  null => 'Proqramdan asılı',
  (:final min, :final max) when min == max => '~${euros(min)}',
  (:final min, max: _) => 'ən azı ${euros(min)}',
};

/// When something closes next. [open] is null when the opening month is unknown.
class ClosingTime {
  const ClosingTime(this.label, this.days, {this.date, this.month, this.open});
  final String label;

  /// Null: unknown. For a usual month, counted to its end.
  final int? days;
  final DateTime? date;
  final int? month;
  final bool? open;

  /// For sorting: soonest first, exact dates before estimates, unknown last.
  double get order => days == null ? double.infinity : days! + (date == null ? 0.5 : 0);

  static ClosingTime of({DateTime? deadline, int? opens, int? closes, required DateTime now}) {
    if (deadline != null && daysUntil(deadline, now) >= 0) {
      final days = daysUntil(deadline, now);
      return ClosingTime(days == 0 ? 'Bu gün bağlanır' : '${formatDate(deadline)}, ${daysLeft(days)}', days, date: deadline, open: true);
    }
    if (closes == null || closes < 1 || closes > 12) return const ClosingTime('Tarix dəyişir, ətraflıya bax', null);
    // The last day of the closing month, this year or next.
    var end = DateTime(now.year, closes + 1, 0);
    if (daysUntil(end, now) < 0) end = DateTime(now.year + 1, closes + 1, 0);
    // The window can go over the new year.
    final open = opens == null ? null : (opens <= closes ? now.month >= opens && now.month <= closes : now.month >= opens || now.month <= closes);
    String month(int m) => monthName(DateTime(2000, m));
    return ClosingTime(
      switch (open) {
        true => 'Açıqdır, adətən bağlanır: ${month(closes)}',
        false => 'Açılır: ${month(opens!)}',
        null => 'Adətən bağlanır: ${month(closes)}',
      },
      daysUntil(end, now),
      month: closes,
      open: open,
    );
  }
}

/// Why something doesn't fit "Mənim planım"; empty when it does.
List<String> scholarshipMisses(Scholarship s, StudentPrefs p) => [
  if (p.level != null && !s.levels.contains(p.level)) 'Səviyyən üçün deyil',
  if (p.field != null && s.fields.isNotEmpty && !s.fields.contains(p.field)) 'İxtisasın üçün deyil',
];

List<String> universityMisses(University u, StudentPrefs p) => [
  if (p.level != null && !u.levels.contains(p.level)) 'Səviyyən üçün deyil',
  if (p.field != null && !u.fields.contains(p.field)) 'İxtisasın üçün deyil',
  // Only when even the cheapest programme is over it.
  if (p.budget > 0 && (u.yearlyCost?.min ?? 0) > p.budget) 'Büdcədən bahadır',
  if (p.ielts > 0 && u.minIelts != null && p.ielts < u.minIelts!) 'IELTS ${shortNumber(u.minIelts!)} lazımdır',
];

String shortNumber(double n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

/// Roadmap steps the app ticks by itself; the rest are ticked by hand.
Map<String, bool> autoSteps(StudentPrefs p, Iterable<String> universities, Iterable<String> scholarships) {
  final all = [...universities, ...scholarships];
  return {
    'goal': p.level != null && p.field != null,
    'language': p.ielts > 0,
    'budget': p.budget > 0,
    'shortlist': universities.length >= 5,
    'scholarships': scholarships.isNotEmpty,
    'submit': all.any((s) => s == 'applied' || s == 'accepted'),
    'decide': all.contains('accepted'),
  };
}

const autoHints = {
  'goal': '“Mənim planım”da səviyyə və ixtisas seçəndə tamamlanır',
  'language': '“Mənim planım”da IELTS balını qeyd edəndə tamamlanır',
  'budget': '“Mənim planım”da illik büdcəni qeyd edəndə tamamlanır',
  'shortlist': 'Siyahına 5 universitet əlavə edəndə tamamlanır',
  'scholarships': 'Ən azı bir təqaüdü yadda saxlayanda tamamlanır',
  'submit': 'Siyahında bir statusu “Müraciət edilib” edəndə tamamlanır',
  'decide': 'Bir yerin statusunu “Qəbul olunub” edəndə tamamlanır',
};
