import 'content.dart';
import 'dates.dart';
import 'filters.dart';
import 'model.dart';
import 'person.dart';

/// One message of the chat.
class ChatLine {
  const ChatLine(this.text, {this.mine = false, this.ids = const [], this.next = const [], this.source = ''});
  final String text;

  /// Written by the person.
  final bool mine;

  /// Openings shown under the answer.
  final List<String> ids;

  /// Questions to ask next.
  final List<String> next;

  /// Said under answers that the app found by itself, without the AI.
  final String source;

  Map<String, dynamic> toJson() => {'text': text, 'mine': mine, 'ids': ids, 'next': next, 'source': source};

  static ChatLine? fromJson(Object? j) => switch (j) {
    {'text': final String text, 'mine': final bool mine, 'ids': final List<dynamic> ids, 'next': final List<dynamic> next, 'source': final String source} =>
      ChatLine(text, mine: mine, ids: ids.cast(), next: next.cast(), source: source),
    _ => null,
  };
}

/// What a question asks for, as far as the app understands it without the AI.
class Wish {
  const Wish({
    this.country,
    this.kind,
    this.topic,
    this.program,
    this.month,
    this.age,
    this.online = false,
    this.funded = false,
    this.soon = false,
    this.mine = false,
  });

  /// ISO code, so "Italy" and "İtaliya" are the same.
  final String? country;
  final String? kind;
  final String? topic;
  final String? program;
  final int? month;
  final int? age;
  final bool online;
  final bool funded;
  final bool soon;
  final bool mine;

  bool get empty => country == null && kind == null && topic == null && program == null && month == null && age == null && !online && !funded && !soon && !mine;

  /// This one, changed by what was said later.
  Wish then(Wish w) => Wish(
    country: w.country ?? (w.online ? null : country),
    kind: w.kind ?? kind,
    topic: w.topic ?? topic,
    program: w.program ?? program,
    month: w.month ?? month,
    age: w.age ?? age,
    online: w.online || (online && w.country == null),
    funded: w.funded || funded,
    soon: w.soon || soon,
    mine: w.mine || mine,
  );

  bool fits(Opportunity o, DateTime now, List<String> interests) =>
      (country == null || Content.all.places[o.country]?.code == country) &&
      (kind == null || o.kind == kind) &&
      (topic == null || o.interests.contains(topic)) &&
      (program == null || o.program == program) &&
      (month == null || o.startDate?.month == month || (o.startDate == null && o.deadline.month == month)) &&
      (age == null || const {null, AgeFit.ok}.contains(ageFit(o, (o.startDate ?? o.deadline).year - age!))) &&
      (!online || o.isOnline) &&
      (!funded || o.fullyFunded) &&
      (!soon || daysUntil(o.deadline, now) <= 7) &&
      (!mine || interests.isEmpty || o.interests.any(interests.contains));

  /// "Almaniya, təlim kursu, xərclər tam qarşılanır"
  String get label {
    final parts = [
      if (country != null) Content.all.places.entries.firstWhere((p) => p.value.code == country).key,
      ?program,
      if (online) 'onlayn',
      if (kind != null) kinds[kind]!.toLowerCase(),
      if (topic != null) topics[topic]!.toLowerCase(),
      if (month != null) monthName(DateTime(2000, month!)),
      if (age != null) '$age yaş',
      if (funded) 'xərclər tam qarşılanır',
      if (soon) '7 gün içində bağlanır',
      if (mine) 'maraqlarına uyğun',
    ];
    final text = parts.join(', ');
    return text.isEmpty ? '' : text[0].toUpperCase() + text.substring(1);
  }

  /// The same with one condition less, the least important first.
  Iterable<Wish> get wider sync* {
    Wish w = this;
    if (w.month != null) yield w = Wish(country: country, kind: kind, topic: topic, program: program, age: age, online: online, funded: funded, soon: soon);
    if (w.funded || w.soon) yield w = Wish(country: country, kind: kind, topic: topic, program: program, age: age, online: online);
    if (w.topic != null && (country != null || kind != null)) yield w = Wish(country: country, kind: kind, program: program, age: age, online: online);
    if (w.kind != null && country != null) yield w = Wish(country: country, age: age);
    if (country != null && kind != null) yield Wish(kind: kind, age: age);
  }
}

/// Beginnings of words, because Azerbaijani adds its endings to them. Without marks, as [plain] writes.
const _kindWords = {
  'volunteering': ['konullu', 'volunteer'],
  'training': ['telim', 'trening', 'training', 'kurs'],
  'youth_exchange': ['mubadil', 'exchange'],
  'seminar': ['seminar', 'konfrans', 'forum', 'sammit', 'summit', 'conference'],
};
const _topicWords = {
  'environment': ['ekolog', 'etraf', 'iqlim', 'tebiet', 'yasil'],
  'education': ['tehsil', 'muellim', 'pedaqoj'],
  'human_rights': ['huquq'],
  'culture_arts': ['medeniy', 'incesenet', 'musiqi', 'teatr', 'foto', 'kino'],
  'sports': ['idman', 'futbol'],
  'digital': ['reqemsal', 'texnolog', 'proqramlas', 'komputer', 'digital'],
  'inclusion': ['inkluz', 'elil'],
  'health': ['saglam', 'tibb', 'psixolo'],
  'entrepreneurship': ['sahibkar', 'biznes', 'startap', 'startup'],
  'peace': ['sulh', 'dialoq'],
};
const _programWords = {
  'Erasmus+': ['erasmus'],
  'European Solidarity Corps': ['solidarity', 'esc'],
  'SALTO-Youth': ['salto'],
  'UN Volunteers': ['bmt', 'unv'],
  'ASAN Könüllüləri': ['asan'],
};
const _endings = 'n?(da|de|dan|den|daki|deki|a|e|ya|ye|i|u|in|un|nin|nun|li|lu|dir|dur|la|le)?';

List<String> _words(String text) => plain(text).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
bool _starts(List<String> words, List<String> beginnings) => words.any((w) => beginnings.any(w.startsWith));

Wish understand(String text) {
  final words = _words(text);
  final all = words.join(' ');
  String? pick(Map<String, List<String>> from) => from.entries.where((e) => _starts(words, e.value)).firstOrNull?.key;
  int? month;
  for (var m = 1; m <= 12; m++) {
    if (words.any(RegExp('^${plain(monthName(DateTime(2000, m)))}$_endings\$').hasMatch)) month = m;
  }
  final age = RegExp(r'\b([1-6]\d) ?yas').firstMatch(all);
  return Wish(
    country: Content.all.places.entries.where((p) => RegExp('\\b${_words(p.key).join(' ')}$_endings\\b').hasMatch(all)).firstOrNull?.value.code,
    kind: pick(_kindWords),
    topic: pick(_topicWords),
    program: pick(_programWords),
    month: month,
    age: age == null ? null : int.parse(age[1]!),
    online: _starts(words, const ['onlayn', 'online', 'evden']),
    funded: _starts(words, const ['pulsuz', 'odenissiz', 'xerc', 'qarsilan', 'maliyyeles']),
    soon: _starts(words, const ['tezlikle', 'bagla']) || ['bu hefte', 'son gun', '7 gun'].any(all.contains),
    mine: _starts(words, const ['uygun', 'tovsiye', 'meslehet']) && _starts(words, const ['mene', 'menim', 'maraq']),
  );
}

/// How many of the answer's keywords the question has.
int answerScore(Answer a, List<String> words) =>
    a.keywords.toSet().where((k) => words.contains(k) || (k.length >= 4 && words.any((w) => w.startsWith(k)))).length;

/// Answers from the openings on the phone: at once, without internet and without an account.
/// Finds and counts, and says so when it doesn't know. [before] is what the last question asked for.
({ChatLine line, Wish wish}) answerFromList(
  String question, {
  required List<Opportunity> open,
  required DateTime now,
  Wish before = const Wish(),
  Profile? profile,
  Opportunity? about,
  String source = '',
}) {
  final words = _words(question);
  final interests = profile?.interests ?? const <String>[];
  final sorted = sortByDeadline(open, now);
  var wish = understand(question);
  ({ChatLine line, Wish wish}) say(String text, [Iterable<Opportunity> found = const []]) => (
    line: ChatLine(
      text,
      ids: [for (final o in found.take(4)) o.id],
      next: suggestions(open, now, except: question).take(3).toList(),
      source: source,
    ),
    wish: wish,
  );

  if (about != null && wish.country == null && wish.kind == null && wish.topic == null) return say(_facts(about, words, now), [about]);
  if (words.length <= 3 && words.any(const {'salam', 'salamlar', 'hello', 'hi', 'hey'}.contains)) {
    return say('Salam! Ölkəni, mövzunu və ya nə vaxt getmək istədiyini yaz, açıq fürsətlərdən uyğun olanları tapım.');
  }
  if (words.length <= 4 && _starts(words, const ['sagol', 'tesekkur', 'minnetdar'])) return say('Dəyməz! Uğurlar.');

  // Questions about how things work have ready answers.
  final ready = [...Content.all.answers]..sort((a, b) => answerScore(b, words) - answerScore(a, words));
  final how = words.any(const {'nece', 'nedir', 'niye', 'neler', 'haradan', 'kim'}.contains);
  final broad = wish.country == null && wish.kind == null && wish.topic == null && wish.month == null && wish.age == null && !wish.online && !wish.soon;
  if (answerScore(ready.first, words) > 0 && (wish.empty || (how && broad))) {
    return say(ready.first.answer, wish.empty ? const [] : sorted.where((o) => wish.fits(o, now, interests)));
  }

  // "Bəs İtaliyada?" goes on from the last question.
  if (!wish.empty && _starts(words.take(1).toList(), const ['bes', 'onda', 'yalniz', 'ancaq', 'onlardan', 'bunlardan', 'hem'])) wish = before.then(wish);
  if (!wish.empty) {
    final found = sorted.where((o) => wish.fits(o, now, interests)).toList();
    if (found.isNotEmpty) {
      final more = found.length > 4 ? ' Son tarixi ən yaxın olanlar:' : '';
      return say('${wish.label}: ${found.length} açıq fürsət var. İlk son tarix ${formatDate(found.first.deadline)}.$more', found);
    }
    for (final w in wish.wider) {
      final near = sorted.where((o) => w.fits(o, now, interests)).toList();
      if (near.isNotEmpty) return say('Hazırda tam belə fürsət yoxdur (${wish.label.toLowerCase()}). Ən yaxın olanlar:', near);
    }
    return say('Hazırda belə açıq fürsət yoxdur (${wish.label.toLowerCase()}). Yeniləri hər gün əlavə olunur, axtarışı saxlasan ana səhifədə görəcəksən.');
  }

  // Words of the title, the organiser or the description.
  final useful = words.where((w) => w.length >= 4 && !_common.any(w.startsWith)).toList();
  final scores = {
    for (final o in sorted) o: useful.where((w) => Filters(query: w.length > 6 ? w.substring(0, 6) : w).apply([o], now).isNotEmpty).length,
  };
  final found = sorted.where((o) => scores[o]! > 0).toList()..sort((a, b) => scores[b]! - scores[a]!);
  if (useful.isNotEmpty && found.isNotEmpty) return say('Bu sözlərə görə tapdıqlarım:', found);
  if (_starts(words, const ['furset', 'proqram', 'goster', 'tap', 'hansi', 'nece', 'ne'])) {
    return say('Hazırda ${sorted.length} açıq fürsət var. Son tarixi ən yaxın olanlar:', sorted);
  }
  return say('Bunu fürsətlərin arasında tapmadım. Ölkə, mövzu, proqram və ya ay yaz, məsələn: "Fevralda İtaliyada təlim".');
}

/// Words that say nothing about which opening is meant.
const _common = [
  'furset',
  'proqram',
  'goster',
  'hansi',
  'haqqinda',
  'barede',
  'isteyir',
  'lazim',
  'olan',
  'acig',
  'aciq',
  'meni',
  'mene',
  'menim',
  'varmi',
  'necedir',
  'edim',
];

String _facts(Opportunity o, List<String> words, DateTime now) {
  final deadline = 'Son tarix ${formatDate(o.deadline)} (${daysLeft(daysUntil(o.deadline, now)).toLowerCase()}).';
  final trip = formatRange(o.startDate, o.endDate);
  final ages = o.ages;
  if (_starts(words, const ['xerc', 'pul', 'odenis', 'maliyye'])) return 'Xərclər: ${costNames[o.costs]!.toLowerCase()}. Dəqiq şərtləri rəsmi səhifədə yoxla.';
  if (_starts(words, const ['yas'])) {
    if (ages == null) return 'Yaş həddi elanda ayrıca göstərilməyib. Rəsmi səhifədə yoxla.';
    return 'Bu növ proqramlar adətən ${ages.$2 == null ? '${ages.$1} və yuxarı' : '${ages.$1}–${ages.$2}'} yaş üçündür. Dəqiq şərt rəsmi səhifədədir.';
  }
  if (_starts(words, const ['hara', 'yer', 'olke', 'seher'])) return o.place.isEmpty ? 'Yer elanda göstərilməyib.' : 'Yer: ${o.place}.';
  if (_starts(words, const ['tarix', 'vaxt', 'bagla', 'deadline', 'ne'])) return '$deadline${trip.isEmpty ? '' : ' Proqramın tarixi: $trip.'}';
  if (_starts(words, const ['muraciet', 'nece', 'sened'])) {
    return '$deadline ${o.sendingOrg.isEmpty ? 'Müraciət rəsmi səhifədə edilir.' : 'Müraciət "${o.sendingOrg}" təşkilatı vasitəsilə edilir.'} '
        'Hazırla: ${checklistFor(o, accepted: false).values.map((s) => s.toLowerCase()).join(', ')}.';
  }
  return '${[o.place, trip].where((s) => s.isNotEmpty).join(', ')}. $deadline Xərclər: ${costNames[o.costs]!.toLowerCase()}. Qalanı rəsmi səhifədədir.';
}

/// Questions that have an answer now.
Iterable<String> suggestions(List<Opportunity> open, DateTime now, {String except = ''}) {
  final byCountry = <String, int>{};
  for (final o in open) {
    if (!o.isOnline && Content.all.places.containsKey(o.country)) byCountry[o.country] = (byCountry[o.country] ?? 0) + 1;
  }
  final countries = byCountry.keys.toList()..sort((a, b) => byCountry[b]! - byCountry[a]!);
  return [
    if (open.any((o) => daysUntil(o.deadline, now) <= 7)) 'Bu həftə nə bağlanır?',
    if (open.any((o) => o.fullyFunded)) 'Xərcləri tam qarşılananlar',
    if (countries.isNotEmpty) '${countries.first}: hansı fürsətlər var?',
    if (open.any((o) => o.isOnline)) 'Onlayn proqramlar',
    'Motivasiya məktubunu necə yazım?',
    if (countries.length > 1) '${countries[1]}: hansı fürsətlər var?',
  ].where((s) => s != except);
}
