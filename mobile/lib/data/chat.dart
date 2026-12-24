import 'dart:math';

import 'content.dart';
import 'dates.dart';
import 'details.dart';
import 'filters.dart';
import 'model.dart';
import 'person.dart';

/// One message of the chat.
class ChatLine {
  const ChatLine(this.text, {this.mine = false, this.ids = const [], this.next = const [], this.source = '', this.guide = '', this.local = ''});
  final String text;

  /// Written by the person.
  final bool mine;

  /// Openings shown under the answer.
  final List<String> ids;

  /// Questions to ask next.
  final List<String> next;

  /// Said under answers that the app found by itself, without the AI.
  final String source;

  /// Address of a guide shown under the answer.
  final String guide;

  /// Id of a local programme shown under the answer.
  final String local;

  Map<String, dynamic> toJson() => {'text': text, 'mine': mine, 'ids': ids, 'next': next, 'source': source, 'guide': guide, 'local': local};

  static ChatLine? fromJson(Object? j) => switch (j) {
    {'text': final String text, 'mine': final bool mine, 'ids': final List<dynamic> ids, 'next': final List<dynamic> next, 'source': final String source} =>
      ChatLine(text, mine: mine, ids: ids.cast(), next: next.cast(), source: source, guide: '${j['guide'] ?? ''}', local: '${j['local'] ?? ''}'),
    _ => null,
  };
}

/// What a question asks for, as far as the app understands it without the AI.
class Wish {
  const Wish({
    this.country,
    this.city,
    this.region,
    this.kind,
    this.topic,
    this.program,
    this.month,
    this.age,
    this.online = false,
    this.funded = false,
    this.paid = false,
    this.soon = false,
    this.fresh = false,
    this.length,
  });

  /// ISO code, so "Italy" and "İtaliya" are the same.
  final String? country;
  final String? city;

  /// europe or abroad
  final String? region;
  final String? kind;
  final String? topic;
  final String? program;
  final int? month;
  final int? age;
  final bool online;
  final bool funded;

  /// Not everything is covered.
  final bool paid;
  final bool soon;

  /// Added in the last two weeks.
  final bool fresh;

  /// short or long
  final String? length;

  bool get placed => country != null || city != null || region != null || online;
  bool get empty =>
      !placed && kind == null && topic == null && program == null && month == null && age == null && !funded && !paid && !soon && !fresh && length == null;

  /// This one, changed by what was said later.
  Wish then(Wish w) => Wish(
    country: w.placed ? w.country : country,
    city: w.placed ? w.city : city,
    region: w.placed ? w.region : region,
    online: w.placed ? w.online : online,
    kind: w.kind ?? kind,
    topic: w.topic ?? topic,
    program: w.program ?? program,
    month: w.month ?? month,
    age: w.age ?? age,
    funded: w.funded || (funded && !w.paid),
    paid: w.paid || (paid && !w.funded),
    soon: w.soon || soon,
    fresh: w.fresh || fresh,
    length: w.length ?? length,
  );

  Wish without({bool month = false, bool money = false, bool topic = false, bool kind = false, bool place = false, bool time = false}) => Wish(
    country: place ? null : country,
    city: place ? null : city,
    region: place ? null : region,
    online: !place && online,
    kind: kind ? null : this.kind,
    topic: topic ? null : this.topic,
    program: program,
    month: month ? null : this.month,
    age: age,
    funded: !money && funded,
    paid: !money && paid,
    soon: !time && soon,
    fresh: !time && fresh,
    length: time ? null : length,
  );

  bool fits(Opportunity o, DateTime now) {
    final code = Content.all.places[o.country]?.code;
    final days = o.startDate == null || o.endDate == null ? null : daysUntil(o.endDate!, o.startDate!) + 1;
    return (country == null || (code == country && !o.isOnline)) &&
        (city == null || plain(o.city) == city) &&
        (region == null || (!o.isOnline && code != null && code != 'AZ' && (region == 'abroad' || _europe.contains(code)))) &&
        (kind == null || o.kind == kind) &&
        (topic == null || o.interests.contains(topic)) &&
        (program == null || o.program == program) &&
        // A programme without a deadline belongs to no month.
        (month == null || o.startDate?.month == month || (o.startDate == null && !o.alwaysOpen && o.deadline.month == month)) &&
        (age == null || const {null, AgeFit.ok}.contains(ageFit(o, yearOf(o) - age!))) &&
        (!online || o.isOnline) &&
        (!funded || o.fullyFunded) &&
        (!paid || const {'none', 'partial'}.contains(o.costs)) &&
        (!soon || daysUntil(o.deadline, now) <= 7) &&
        (!fresh || now.difference(o.createdAt).inDays < 14) &&
        (length == null || (days != null && (length == 'short' ? days <= 21 : days >= 45)));
  }

  /// "Türkiyədə", or empty when no place was asked for.
  String get where => switch (this) {
    Wish(online: true) => 'Onlayn',
    Wish(:final city?) => inPlace(_title(city)),
    Wish(:final country?) => inPlace(Content.all.places.entries.firstWhere((p) => p.value.code == country).key),
    Wish(region: 'europe') => 'Avropada',
    Wish(region: 'abroad') => 'Xaricdə',
    _ => '',
  };

  /// The conditions besides the place: "təlim kursu, xərclər tam qarşılanır".
  String get about => [
    ?program,
    if (kind != null) kinds[kind]!.toLowerCase(),
    if (topic != null) topics[topic]!.toLowerCase(),
    if (month != null) monthName(DateTime(2000, month!)),
    if (age != null) '$age yaş',
    if (length == 'short') '3 həftəyə qədər',
    if (length == 'long') 'uzunmüddətli',
    if (funded) 'xərclər tam qarşılanır',
    if (paid) 'xərcin hamısı qarşılanmır',
    if (soon) '7 gün içində bağlanır',
    if (fresh) 'son 2 həftədə əlavə olunub',
  ].join(', ');

  static String _title(String city) => city.isEmpty ? city : city[0].toUpperCase() + city.substring(1);
}

/// "Türkiyədə", "Polşada", "ABŞ-da": the last vowel decides the ending.
String inPlace(String name) {
  if (name.length <= 4 && name == name.toUpperCase()) return '$name-da';
  final vowels = RegExp('[aıouəeiöüAIOUƏEİÖÜ]').allMatches(name).map((m) => m[0]!.toLowerCase());
  return '$name${vowels.isNotEmpty && 'aıou'.contains(vowels.last) ? 'da' : 'də'}';
}

const _europe = {
  'AL', 'AD', 'AT', 'BE', 'BA', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', 'HU', 'IS', 'IE', 'IT', 'XK', 'LV', 'LI', 'LT', 'LU', //
  'MT', 'MD', 'MC', 'ME', 'NL', 'MK', 'NO', 'PL', 'PT', 'RO', 'RS', 'SK', 'SI', 'ES', 'SE', 'CH', 'UA', 'GB', 'BY', 'SM',
};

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
  'digital': ['reqemsal', 'texnolog', 'proqramlasdir', 'komputer', 'digital'],
  'inclusion': ['inkluz', 'elil'],
  'health': ['saglaml', 'tibb', 'psixolo'],
  'entrepreneurship': ['sahibkar', 'biznes', 'startap', 'startup'],
  'peace': ['sulh', 'dialoq'],
};
const _programWords = {
  'Erasmus+': ['erasmus'],
  'European Solidarity Corps': ['solidarity', 'esc', 'hemreylik'],
  'SALTO-Youth': ['salto'],
  'UN Volunteers': ['bmt', 'unv'],
  'ASAN Könüllüləri': ['asan'],
};

/// Other names people use for a country.
const _countryWords = {
  'US': ['amerika', 'usa'],
  'GB': ['ingiltere', 'britaniya', 'london'],
  'KR': ['koreya'],
  'AE': ['dubay', 'emirlik'],
  'AZ': ['baki', 'yerli'],
};
const _endings = 'n?(da|de|dan|den|daki|deki|a|e|ya|ye|i|u|in|un|nin|nun|li|lu|dir|dur|la|le)?';

List<String> _words(String text) => plain(text).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();

/// Whether a word begins so. Longer ones may have one wrong letter: "mubadele", "konulu".
bool _begins(String word, String beginning) {
  if (word.startsWith(beginning)) return true;
  if (beginning.length < 6 || word.length < beginning.length - 1 || word[0] != beginning[0]) return false;
  return [
    for (final n in [beginning.length - 1, beginning.length, beginning.length + 1])
      if (n <= word.length) _distance(word.substring(0, n), beginning),
  ].any((d) => d <= 1);
}

int _distance(String a, String b) {
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add([next[j - 1] + 1, row[j] + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)].reduce(min));
    }
    row = next;
  }
  return row.last;
}

/// A beginning of several words has to stand in the question as it is.
bool _has(List<String> words, List<String> beginnings) =>
    beginnings.any((b) => b.contains(' ') ? ' ${words.join(' ')}'.contains(' $b') : words.any((w) => _begins(w, b)));

/// Reads the conditions out of a question. [cities] are the ones the openings are in.
Wish understand(String text, {Iterable<String> cities = const []}) {
  final words = _words(text);
  final all = words.join(' ');
  String? pick(Map<String, List<String>> from) => from.entries.where((e) => _has(words, e.value)).firstOrNull?.key;
  bool named(String name) => RegExp('\\b${_words(name).join(' ')}$_endings\\b').hasMatch(all);
  int? month;
  for (var m = 1; m <= 12; m++) {
    if (words.any(RegExp('^${plain(monthName(DateTime(2000, m)))}$_endings\$').hasMatch)) month = m;
  }
  final age = RegExp(r'\b([1-6]\d) ?yas').firstMatch(all);
  final free = _has(words, const ['pulsuz', 'odenissiz', 'havayi', 'qarsilan', 'maliyyeles']) || (_has(words, const ['xerc']) && !_has(words, const ['oz']));
  return Wish(
    country: Content.all.places.entries.where((p) => named(p.key)).firstOrNull?.value.code ?? pick(_countryWords),
    city: cities.map(plain).where((c) => c.length > 2 && named(c)).firstOrNull,
    region: _has(words, const ['avropa', 'europe', 'sengen']) ? 'europe' : (_has(words, const ['xaric', 'olkeden kenar']) ? 'abroad' : null),
    kind: pick(_kindWords),
    topic: pick(_topicWords),
    program: pick(_programWords),
    month: month,
    age: age == null ? null : int.parse(age[1]!),
    online: _has(words, const ['onlayn', 'online', 'evden', 'mesafeden']),
    funded: free,
    paid: !free && (_has(words, const ['pullu', 'odenisli', 'odenmeli']) || all.contains('oz hesabina') || all.contains('oz xerc')),
    soon: _has(words, const ['tezlikle', 'baglan', 'tecili']) || ['bu hefte', 'son gun', '7 gun', 'en yaxin'].any(all.contains),
    fresh: _has(words, const ['yeni', 'teze']) || all.contains('son elave'),
    length: _has(words, const ['qisa']) ? 'short' : (_has(words, const ['uzun', 'ayliq']) ? 'long' : null),
  );
}

/// Words that many programmes have in their names.
final _nameWords = RegExp(r'^(konullu|azerbaycan|proqram|cemiyyet|ittifaq|birliy|teskilat|layihe|merkez|fond|inkisaf|gencl|ve$)');

/// The local programme that a question names, also one that takes nobody now: "ASAN könüllüsü necə olum?".
/// Short names are also everyday words (dost, yarat), so those need "könüllü" next to them, or capitals.
LocalProgram? localIn(String question) {
  final words = _words(question);
  final volunteer = words.any((w) => w.startsWith('konullu'));
  List<String> split(String name) => name.split(RegExp(r'[^\p{L}\d]+', unicode: true)).where((n) => n.isNotEmpty).toList();
  // With or without an ending, which is short after a short word: "dosta", but not "dostlarım".
  bool same(String word, String n) => word.startsWith(n) && (n.length > 4 || word.length <= n.length + 2);
  bool sure(String n) =>
      plain(n).length > 5 ||
      volunteer ||
      (n == n.toUpperCase() && RegExp('(^|[^\\p{L}])$n(?!\\p{Lu})', unicode: true).hasMatch(question));
  bool inOrder(List<String> names) {
    for (var i = 0; i + names.length <= words.length; i++) {
      if (names.indexed.every((n) => same(words[i + n.$1], plain(n.$2)))) return true;
    }
    return false;
  }

  int size(Iterable<String> names) => names.join().length;
  // How much of the question is the name of this programme.
  int match(LocalProgram p) {
    final own = split(p.name).where((n) => !_nameWords.hasMatch(plain(n)));
    final phrases = [p.name, ...p.aka].map(split).where((names) => inOrder(names) && (names.length > 1 || sure(names.first)));
    return [0, if (own.every((n) => sure(n) && words.any((w) => same(w, plain(n))))) size(own), ...phrases.map(size)].reduce(max);
  }

  LocalProgram? best;
  var most = 0;
  for (final p in Content.all.localPrograms) {
    final n = match(p);
    if (n > most) (best, most) = (p, n);
  }
  return best;
}

/// What the answers are made from.
class Asked {
  Asked(
    this.question, {
    required Iterable<Opportunity> open,
    required this.now,
    this.saved = const {},
    this.profile,
    this.about,
    this.before = const Wish(),
    this.shown = const [],
    this.turn = 0,
    this.source = '',
  }) : open = sortByDeadline(open, now);
  final String question;

  /// By deadline.
  final List<Opportunity> open;
  final DateTime now;
  final Map<String, SavedEntry> saved;
  final Profile? profile;

  /// The opening the questions are about, when asked from its page.
  final Opportunity? about;

  /// What the last question asked for, and what was shown since the conversation began.
  final Wish before;
  final List<String> shown;

  /// Counts the answers, so that the same question is not answered with the same words.
  final int turn;
  final String source;

  late final List<String> words = _words(question);
  late final String all = words.join(' ');
  bool has(List<String> beginnings) => _has(words, beginnings);
  bool any(Set<String> whole) => words.any(whole.contains);
  String pick(List<String> texts) => texts[turn % texts.length];
  int days(Opportunity o) => daysUntil(o.deadline, now);
}

typedef Reply = ({ChatLine line, Wish wish, bool sure});

/// Answers from what is on the phone: at once, without internet and without an account.
///
/// Each kind of question has a template. Similar questions reach the same one, and the words, the
/// openings and the numbers in the answer come from the current list, so they change with it.
/// [Reply.sure] is false when no template fits; then the AI is asked, if there is one.
Reply answerFromList(Asked q) {
  var wish = understand(q.question, cities: [for (final o in q.open) o.city]);
  Reply say(String text, {Iterable<Opportunity> found = const [], String guide = '', String local = '', bool sure = true}) => (
    line: ChatLine(
      text,
      ids: [for (final o in found.take(4)) o.id],
      next: suggestions(q.open, q.now, saved: q.saved, turn: q.turn + 1, except: q.question).take(3).toList(),
      source: q.source,
      guide: guide,
      local: local,
    ),
    wish: wish,
    sure: sure,
  );

  final about = q.about;
  if (about != null && !wish.placed && wish.kind == null && wish.topic == null) {
    if (_fact(about, q) case final fact?) return say(fact);
  }

  // ---- Small talk ----
  if (q.words.length <= 4 && q.any(const {'salam', 'salamlar', 'hello', 'hi', 'hey', 'aloha'})) {
    final first = q.open.firstOrNull;
    return say(
      first == null
          ? 'Salam! Hazırda açıq fürsət yoxdur, yenisi çıxan kimi burada görəcəksən.'
          : q.pick([
              if (!first.alwaysOpen) 'Salam! Bu gün ${q.open.length} açıq fürsət var. Ən tez bağlanan “${first.title}”, ${_left(first, q)}.',
              'Salam! Hara getmək istəyirsən? Ölkəni, mövzunu və ya ayı yaz, tapım.',
              'Salam! İstəsən, sənə uyğun olanı mən seçim. “Mənə nə uyğundur?” yaz.',
            ]),
    );
  }
  if (q.words.length <= 5 && q.has(const ['sagol', 'tesekkur', 'minnetdar', 'cox yaxsi'])) {
    return say(q.pick(const ['Dəyməz! Uğurlar.', 'Buyur. Başqa sualın olsa, yaz.', 'Həmişə! Müraciəti son günə saxlama.']));
  }
  if (q.all.contains('sen kim') || q.has(const ['bacarir', 'komek ede']) && q.words.length <= 6) {
    return say(
      'Openly-dəki ${q.open.length} açıq fürsəti tanıyıram: ölkəyə, mövzuya, aya, yaşa və xərclərə görə tapıram, sənə uyğun olanı seçirəm. '
      'Müraciət, məktub və viza barədə də kömək edirəm.',
    );
  }

  // ---- The person's own list ----
  if (q.has(const ['siyahim', 'saxladig', 'saxlamis', 'muracietler']) || (q.has(const ['muraciet']) && q.has(const ['etmis', 'etdiy']))) {
    return _ownList(q, say);
  }

  // ---- What suits the person ----
  final more = q.words.length <= 4 && q.has(const ['basqa', 'daha', 'diger', 'davam', 'novbeti']);
  if (q.has(const ['uygun', 'tovsiye', 'meslehet', 'teklif', 'surpriz', 'tesaduf']) ||
      q.all.contains('en yaxsi') ||
      (q.has(const ['hansi', 'neye', 'hara']) && q.has(const ['muraciet', 'getmeli', 'gedim']))) {
    final from = wish.empty ? q.open : q.open.where((o) => wish.fits(o, q.now)).toList();
    final best = recommend(q, from: from.isEmpty ? q.open : from);
    if (best != null) return say(best.text, found: [best.item]);
  }

  // ---- How things work ----
  final how = q.any(const {'nece', 'nedir', 'niye', 'neler', 'haradan', 'demekdir', 'kimler', 'kim', 'lazimdir', 'lazim'}) || q.has(const ['izah']);
  if (wish.program case final name? when how || q.has(const ['haqqinda', 'barede'])) {
    if (Content.all.program(name) case final p?) {
      final here = q.open.where((o) => o.program == name);
      return say(
        '${q.pick([p.tagline, '${p.name}: ${p.tagline}'])}. ${q.pick([p.who, p.costs, '${p.who} ${p.costs}'])} '
        '${here.isEmpty ? 'Hazırda bu proqramda açıq fürsət yoxdur.' : 'Hazırda ${here.length} açıq fürsəti var.'}',
        found: here,
      );
    }
  }
  if (localIn(q.question) case final local? when !(more && wish.empty)) {
    final here = q.open.where((o) => o.program == local.name).toList();
    if (here.isNotEmpty) {
      if (_fact(here.first, q) case final fact?) return say(fact, found: here);
    }
    return say(
      [
        '${local.name}: ${local.tagline}.',
        if (local.status == 'check') 'İndi könüllü götürüb-götürmədiklərini əvvəlcə dəqiqləşdir.',
        if (local.status == 'closed') 'Qəbul hazırda bağlıdır. ${local.season}',
        '${Details.requirementsTitle}: ${local.details.requirements.join('; ')}.',
      ].join(' '),
      found: here,
      local: here.isEmpty ? local.id : '',
    );
  }
  for (final (slug, asked) in [
    ('visa-documents', q.has(const ['viza', 'pasport', 'sigorta']) || (q.has(const ['sened']) && how)),
    ('sending-organisation', q.has(const ['gonderen'])),
    ('youth-exchange', how && wish.kind == 'youth_exchange' && !wish.placed),
    ('motivation-letter', q.has(const ['motivasiya', 'mektub'])),
  ]) {
    if (!asked) continue;
    if (Content.all.guide(slug) case final g?) {
      // Another part of the guide each time.
      final part = g.sections[q.turn % g.sections.length];
      return say('${part.title.replaceFirst(RegExp(r'^\d+\.\s*'), '')}: ${_short(part.paragraphs.first)}', guide: slug);
    }
  }
  if (about != null) return say(_summary(about, q), sure: false);
  if (q.question.toLowerCase().contains('neçə') || q.has(const ['say', 'statistik'])) {
    if (wish.empty && q.age == null) return say(_numbers(q), found: q.open);
  }
  final ready = [...Content.all.answers]..sort((a, b) => answerScore(b, q.words) - answerScore(a, q.words));
  final broad = wish.without(money: true).empty;
  if (answerScore(ready.first, q.words) > 0 && broad && (wish.empty || how || q.any(const {'openly', 'ai', 'limit'}))) return say(ready.first.answer);

  // ---- One opening by its name ----
  final named = wish.placed ? const <Opportunity>[] : _named(q);
  if (named.isNotEmpty) {
    return say(
      named.length == 1 ? _fact(named.single, q) ?? _summary(named.single, q) : 'Bu adla ${named.length} fürsət var. ${_summary(named.first, q)}',
      found: named,
    );
  }

  // ---- Conditions ----
  // "Bəs İtaliyada?" and "Başqa nə var?" go on from the last question.
  final goesOn = !wish.empty && _has(q.words.take(1).toList(), const ['bes', 'onda', 'yalniz', 'ancaq', 'onlardan', 'bunlardan', 'hem']);
  if (goesOn || (more && wish.empty)) wish = q.before.then(wish);
  if (!wish.empty) {
    final found = q.open.where((o) => wish.fits(o, q.now)).toList();
    if (more) {
      final rest = found.where((o) => !q.shown.contains(o.id)).toList();
      return rest.isEmpty ? say('Bu şərtə uyğun başqası yoxdur. Şərti dəyiş, yenidən baxım.') : say('Bunlar da var:', found: rest);
    }
    if (found.isNotEmpty) {
      // Not seen yet first, when there are more than fit.
      if (found.length > 4) found.sort((a, b) => (q.shown.contains(a.id) ? 1 : 0) - (q.shown.contains(b.id) ? 1 : 0));
      return say(_foundText(found, wish, q), found: found);
    }
    if (wish.paid && !wish.placed && wish.kind == null) {
      final unknown = q.open.where((o) => o.costs == 'unknown').toList();
      return say(
        'Xərci öz üzərinə düşən açıq fürsət yoxdur.${unknown.isEmpty ? '' : ' Amma ${unknown.length} elanda xərclər yazılmayıb, rəsmi səhifədə yoxla:'}',
        found: unknown,
      );
    }
    final asked = [wish.where, wish.about].where((s) => s.isNotEmpty).join(', ').toLowerCase();
    for (final w in _wider(wish)) {
      final near = q.open.where((o) => w.fits(o, q.now)).toList();
      if (near.isNotEmpty) return say('Tam belə fürsət hazırda yoxdur ($asked). Ən yaxın olanlar:', found: near);
    }
    return say('Hazırda belə açıq fürsət yoxdur ($asked). ${q.pick(const ['Yeniləri hər gün yoxlanılır.', 'Bildirişləri aç, yenisi çıxanda xəbər verim.'])}');
  }

  // ---- Words of the title, the organiser or the description ----
  final useful = q.words.where((w) => w.length >= 4 && !_common.any(w.startsWith)).toList();
  final scores = {
    for (final o in q.open) o: useful.where((w) => Filters(query: w.length > 6 ? w.substring(0, 6) : w).apply([o], q.now).isNotEmpty).length,
  };
  final found = q.open.where((o) => scores[o]! > 0).toList()..sort((a, b) => scores[b]! - scores[a]!);
  if (useful.isNotEmpty && found.isNotEmpty) return say('Bu sözlərə görə tapdıqlarım:', found: found, sure: useful.length <= 2);
  if (q.open.isNotEmpty && q.has(const ['furset', 'proqram', 'goster', 'elan', 'hansi']) || q.all == 'ne var') {
    return say(_numbers(q), found: q.open);
  }
  return say(
    q.pick(const [
      'Bunu fürsətlərin arasında tapmadım. Ölkə, mövzu, proqram və ya ay yaz, məsələn: “Fevralda İtaliyada təlim”.',
      'Bu suala hazır cavabım yoxdur. “Türkiyədə nə var?” və ya “Pulsuz hansılardır?” kimi yaz, tapım.',
    ]),
    sure: false,
  );
}

extension on Asked {
  int? get age => understand(question).age;
}

/// The best one for the person now, and why. Openings already on the list or shown are left out.
({Opportunity item, String text})? recommend(Asked q, {List<Opportunity>? from}) {
  final p = q.profile;
  final personal = p != null && (p.interests.isNotEmpty || p.wantedKinds.isNotEmpty || p.destinations.isNotEmpty);
  int score(Opportunity o) {
    final days = q.days(o);
    // Enough time to prepare, but not far away.
    final time = days < 2 ? -30 : (days <= 45 ? 15 : 5);
    return time + (personal ? matchScore(o, p).score : (o.fullyFunded ? 40 : 0) + (o.isOnline ? 5 : 0));
  }

  final all = [
    for (final o in from ?? q.open)
      if (!const {AgeFit.young, AgeFit.old}.contains(ageFit(o, p?.birthYear))) o,
  ];
  var list = all.where((o) => !q.saved.containsKey(o.id) && !q.shown.contains(o.id)).toList();
  if (list.isEmpty) list = all.where((o) => !q.saved.containsKey(o.id)).toList();
  if (list.isEmpty) return null;
  list.sort((a, b) => score(b) != score(a) ? score(b) - score(a) : a.deadline.compareTo(b.deadline));
  // The first ones take turns.
  final best = list[q.shown.isEmpty ? q.turn % min(3, list.length) : 0];
  final reasons = [
    if (personal && matchScore(best, p).reasons.contains('maraqların')) 'maraqlarına uyğundur',
    if (best.fullyFunded) 'xərclər tam qarşılanır',
    if (personal && matchScore(best, p).reasons.contains('getmək istədiyin ölkə')) '${best.country} sənin seçdiyin ölkədir',
    if (best.isOnline) 'evdən qoşulursan',
    if (q.days(best) > 7 && !best.alwaysOpen) 'hazırlaşmağa ${q.days(best)} gün var',
  ];
  final why = reasons.isEmpty ? '' : reasons.take(3).join(', ');
  final name = '“${best.title}”';
  return (
    item: best,
    text:
        '${q.pick(['$name sənə uyğundur${why.isEmpty ? '' : ': $why'}.', 'Mən $name seçərdim${why.isEmpty ? '' : ', çünki $why'}.', 'Buna bax: $name.${why.isEmpty ? '' : ' Səbəb: $why.'}'])} '
        '${best.alwaysOpen ? 'Qəbul daimidir.' : 'Son tarix ${best.deadline.day} ${monthName(best.deadline)}.'}${personal ? '' : ' Profilində maraqlarını seçsən, daha dəqiq deyərəm.'}',
  );
}

Reply _ownList(Asked q, Reply Function(String, {Iterable<Opportunity> found, String guide, bool sure}) say) {
  final mine = q.open.where((o) => q.saved.containsKey(o.id)).toList();
  if (mine.isEmpty) {
    final best = recommend(q);
    return best == null ? say('Siyahın hələ boşdur.') : say('Siyahın hələ boşdur. ${best.text}', found: [best.item]);
  }
  int count(String status) => mine.where((o) => q.saved[o.id]!.status == status).length;
  final parts = [
    if (count('saved') > 0) '${count('saved')} saxlanılıb',
    if (count('applied') > 0) '${count('applied')} müraciət edilib',
    if (count('accepted') > 0) '${count('accepted')} qəbul olunub',
  ];
  final next = mine.where((o) => q.saved[o.id]!.status == 'saved').firstOrNull;
  var text = 'Siyahında ${mine.length} açıq fürsət var: ${parts.join(', ')}.';
  if (next != null) {
    final steps = checklistFor(next, accepted: false);
    final left = steps.entries.where((s) => !q.saved[next.id]!.checklist.contains(s.key)).map((s) => s.value).toList();
    text += ' Ən yaxını “${next.title}”, ${_left(next, q)}. ${left.isEmpty ? 'Hazırsan, müraciət et.' : 'Qalan addımlar: ${left.length}.'}';
  }
  return say(text, found: mine);
}

String _foundText(List<Opportunity> found, Wish wish, Asked q) {
  final first = found.first;
  final about = wish.about;
  if (found.length == 1) {
    final head = wish.where.isEmpty ? 'Bir fürsət var' : '${wish.where} bir fürsət var';
    return q.pick(['$head${about.isEmpty ? '' : ' ($about)'}: “${first.title}”. ${_summary(first, q)}', '“${first.title}” uyğun gəlir. ${_summary(first, q)}']);
  }
  final n = found.length;
  final where = wish.where.isEmpty ? '' : '${wish.where} ';
  final funded = found.where((o) => o.fullyFunded).length;
  final nearest = found.reduce((a, b) => a.deadline.isAfter(b.deadline) ? b : a);
  final text = q.pick([
    if (nearest.alwaysOpen) ...[
      '$where$n açıq fürsət var${about.isEmpty ? '' : ' ($about)'}. Hamısına istənilən vaxt müraciət etmək olar.',
      '$where$n fürsət tapdım${about.isEmpty ? '' : ' ($about)'}. Son tarix yoxdur, qəbul daimidir.',
    ] else ...[
      '$where$n açıq fürsət var${about.isEmpty ? '' : ' ($about)'}. İlk son tarix ${nearest.deadline.day} ${monthName(nearest.deadline)}, ${_left(nearest, q)}.',
      '$where$n fürsət tapdım${about.isEmpty ? '' : ' ($about)'}. Ən tez bağlanan “${nearest.title}”, ${_left(nearest, q)}.',
      '$where$n fürsət var${about.isEmpty ? '' : ' ($about)'}. '
          '${wish.funded || funded == 0 || funded == n ? 'Əvvəl “${nearest.title}” elanına bax, ${_left(nearest, q)}.' : 'Onlardan $funded fürsətin xərcləri tam qarşılanır.'}',
    ],
  ]);
  return '${text[0].toUpperCase()}${text.substring(1)}${n > 4 ? ' İlk 4-ü göstərirəm, qalanı üçün “başqa” yaz.' : ''}';
}

/// How many there are, looked at from another side each time.
String _numbers(Asked q) {
  final n = q.open.length;
  if (n == 0) return 'Hazırda açıq fürsət yoxdur.';
  String top(Iterable<String> names) {
    final counts = <String, int>{};
    for (final name in names) {
      counts[name] = (counts[name] ?? 0) + 1;
    }
    final list = counts.keys.toList()..sort((a, b) => counts[b]! - counts[a]!);
    return [for (final name in list.take(3)) '$name (${counts[name]})'].join(', ');
  }

  final funded = q.open.where((o) => o.fullyFunded).length;
  return q.pick([
    'Hazırda $n açıq fürsət var. Növləri: ${top([for (final o in q.open) kinds[o.kind]!.toLowerCase()])}.',
    'Hazırda $n açıq fürsət var, onlardan $funded fürsətin xərcləri tam qarşılanır.',
    'Hazırda $n açıq fürsət var. Yerlər: ${top([for (final o in q.open) o.isOnline ? 'onlayn' : o.country])}.',
  ]);
}

/// The next best things when nothing fits all conditions, the least important condition dropped first.
Iterable<Wish> _wider(Wish w) => [
  w.without(month: true, time: true),
  w.without(month: true, time: true, money: true),
  w.without(month: true, time: true, money: true, topic: true),
  if (w.placed) w.without(month: true, time: true, money: true, topic: true, kind: true),
  if (w.kind != null || w.topic != null) w.without(month: true, time: true, money: true, place: true),
].where((x) => !x.without(month: true).empty && (x.placed || x.kind != null || x.topic != null || x.program != null || x.funded));

/// Openings the question names by a word of their title that says which one is meant.
List<Opportunity> _named(Asked q) {
  bool known(String w) =>
      w.length < 5 ||
      _common.any(w.startsWith) ||
      [..._kindWords.values, ..._topicWords.values, ..._programWords.values].expand((x) => x).any((b) => w.startsWith(b)) ||
      const {'youth', 'work', 'program', 'programme', 'project', 'course', 'international', 'months', 'volunteers', 'online'}.contains(w) ||
      RegExp(r'^\d+$').hasMatch(w) ||
      [for (var m = 1; m <= 12; m++) plain(monthName(DateTime(2000, m)))].any(w.startsWith);
  final asked = q.words.where((w) => !known(w));
  if (asked.isEmpty) return const [];
  final found = [
    for (final o in q.open)
      if (_words(o.title).where((t) => !known(t)).any((t) => asked.any((w) => w.startsWith(t) || (w.length >= 6 && t.startsWith(w))))) o,
  ];
  return found.length <= 3 ? found : const [];
}

/// Words that say nothing about which opening is meant.
const _common = [
  'furset', 'proqram', 'goster', 'hansi', 'haqqi', 'barede', 'istey', 'lazim', 'olan', 'olur', 'acig', 'aciq', 'meni', 'mene', 'menim', 'varmi', //
  'necedir', 'edim', 'gedim', 'getmek', 'elan', 'indi', 'hazir', 'bugun', 'melumat', 'muraciet', 'tarix', 'ucun', 'mumkun', 'gore', 'yaxsi',
];

String _left(Opportunity o, Asked q) => daysLeft(q.days(o)).toLowerCase();

String _short(String text) {
  if (text.length <= 320) return text;
  final end = text.lastIndexOf('. ', 320);
  return end > 80 ? text.substring(0, end + 1) : '${text.substring(0, text.lastIndexOf(' ', 300))}…';
}

const _noDeadline = 'Son tarix yoxdur, istənilən vaxt müraciət edə bilərsən.';

String _summary(Opportunity o, Asked q) {
  final trip = formatRange(o.startDate, o.endDate);
  final where = [o.place, trip].where((s) => s.isNotEmpty).join(', ');
  final until = o.alwaysOpen ? _noDeadline : 'Son tarix ${o.deadline.day} ${monthName(o.deadline)}, ${_left(o, q)}.';
  return '${where.isEmpty ? '' : '$where. '}Xərclər: ${costNames[o.costs]!.toLowerCase()}. $until';
}

/// The answer to a question about one opening; null when the question is about something else.
String? _fact(Opportunity o, Asked q) {
  final ages = o.ages;
  if (q.has(const ['uygun']) && q.profile != null) {
    final fit = ageFit(o, q.profile!.birthYear);
    if (fit == AgeFit.young || fit == AgeFit.old) {
      return 'Yaşın qoyulan həddən kənardır (${ageText(ages!)}). Rəsmi səhifədə yoxla.';
    }
    final match = matchScore(o, q.profile!);
    return match.score >= goodMatch
        ? 'Bəli, sənə uyğundur: ${match.reasons.take(3).join(', ')}.'
        : 'Maraqlarına tam uyğun deyil${match.reasons.isEmpty ? '' : ', üstünlüyü: ${match.reasons.take(2).join(', ')}'}. Şərtlər sənə uyğundursa, yenə yoxla.';
  }
  if (q.has(const ['xerc', 'pul', 'odenis', 'maliyye', 'qiymet'])) {
    return 'Xərclər: ${costNames[o.costs]!.toLowerCase()}. ${o.fullyFunded ? 'Yol pulunun limitini rəsmi səhifədə yoxla.' : 'Dəqiq şərtləri rəsmi səhifədə yoxla.'}';
  }
  if (q.has(const ['yas']) && !q.has(const ['yasay'])) {
    return ages == null
        ? 'Yaş həddi elanda ayrıca göstərilməyib. Rəsmi səhifədə yoxla.'
        : o.statedAges != null
        ? 'Elanda yaş həddi: ${ageText(ages)}.'
        : 'Bu növ proqramlar adətən ${ages.$2 == null ? '${ages.$1} və yuxarı' : '${ages.$1}–${ages.$2}'} yaş üçündür. Dəqiq şərt rəsmi səhifədədir.';
  }
  final needs = Details.of(o.description).requirements;
  if (needs.isNotEmpty && q.has(const ['sert', 'teleb', 'kimler'])) return '${Details.requirementsTitle}: ${needs.join('; ')}.';
  if (q.has(const ['harada', 'yer', 'olke', 'seher'])) return o.place.isEmpty ? 'Yer elanda göstərilməyib.' : 'Yer: ${o.place}.';
  if (q.has(const ['nece gun', 'muddet', 'cekir', 'uzun'])) {
    final (start, end) = (o.startDate, o.endDate);
    return start == null || end == null ? 'Müddət elanda göstərilməyib.' : 'Proqram ${daysUntil(end, start) + 1} gün çəkir: ${formatRange(start, end)}.';
  }
  if (q.has(const ['muraciet', 'sened', 'hazirla'])) {
    return '${o.alwaysOpen ? _noDeadline : 'Son tarix ${formatDate(o.deadline)}.'} ${o.sendingOrg.isEmpty ? 'Müraciət rəsmi səhifədə edilir.' : 'Müraciət “${o.sendingOrg}” təşkilatı vasitəsilə edilir.'} '
        'Hazırla: ${checklistFor(o, accepted: false).values.map((s) => s.startsWith('CV') ? s : s[0].toLowerCase() + s.substring(1)).join(', ')}.';
  }
  if (q.has(const ['tarix', 'vaxt', 'baglan', 'deadline'])) {
    if (o.alwaysOpen) return _noDeadline;
    final trip = formatRange(o.startDate, o.endDate);
    return 'Son tarix ${formatDate(o.deadline)}, ${_left(o, q)}.${trip.isEmpty ? '' : ' Proqramın tarixi: $trip.'}';
  }
  if (q.has(const ['teskilat', 'kim teskil'])) return o.organizer.isEmpty ? 'Təşkilatçı elanda göstərilməyib.' : 'Təşkilatçı: ${o.organizer}.';
  if (q.has(const ['haqqinda', 'nedir', 'ne edec', 'melumat']) && o.description.isNotEmpty) return _short(o.description);
  return null;
}

/// How many of the answer's keywords the question has.
int answerScore(Answer a, List<String> words) =>
    a.keywords.toSet().where((k) => words.contains(k) || (k.length >= 4 && words.any((w) => w.startsWith(k)))).length;

/// Questions that have an answer now. They are made from the list, and take turns.
Iterable<String> suggestions(Iterable<Opportunity> open, DateTime now, {Map<String, SavedEntry> saved = const {}, int turn = 0, String except = ''}) {
  final list = open.toList();
  if (list.isEmpty) return const ['Motivasiya məktubunu necə yazım?', 'Viza üçün nə lazımdır?'].where((s) => s != except);
  final countries = <String, int>{};
  final months = <int, int>{};
  final found = <String, int>{};
  for (final o in list) {
    if (!o.isOnline && Content.all.places.containsKey(o.country)) countries[o.country] = (countries[o.country] ?? 0) + 1;
    if (o.startDate case final d?) months[d.month] = (months[d.month] ?? 0) + 1;
    found[o.kind] = (found[o.kind] ?? 0) + 1;
  }
  List<K> most<K>(Map<K, int> m) => m.keys.toList()..sort((a, b) => m[b]! - m[a]!);
  final others = [
    for (final c in most(countries).take(5)) '${inPlace(c)} hansı fürsətlər var?',
    if (list.any((o) => o.fullyFunded)) 'Pulsuz hansılardır?',
    if (list.any((o) => daysUntil(o.deadline, now) <= 7)) 'Bu həftə nə bağlanır?',
    if (list.any((o) => o.isOnline)) 'Onlayn nə var?',
    if (list.any((o) => const {'none', 'partial'}.contains(o.costs))) 'Pullu hansılardır?',
    for (final k in most(found).where((k) => !const {'online', 'other'}.contains(k)).take(3)) '${kinds[k]} var?',
    for (final m in most(months).take(2)) '${_capital(monthName(DateTime(2000, m)))} ayında nə var?',
    if (list.any((o) => now.difference(o.createdAt).inDays < 14)) 'Yeni nə əlavə olunub?',
    if (saved.isNotEmpty) 'Siyahımda nə var?',
    'Motivasiya məktubunu necə yazım?',
    'Viza üçün nə lazımdır?',
  ];
  // A different start each time, and steps that mix the kinds of questions.
  final step = others.length % 3 == 0 ? 4 : 3;
  final mixed = {for (var i = 0; i < others.length; i++) others[(turn + i * step) % others.length], ...others};
  return ['Mənə nə uyğundur?', ...mixed].where((s) => s != except);
}

String _capital(String s) => s[0].toUpperCase() + s.substring(1);
