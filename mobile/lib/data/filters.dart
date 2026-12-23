import 'dates.dart';
import 'model.dart';

class Filters {
  const Filters({
    this.query = '',
    this.kind,
    this.country,
    this.topic,
    this.program,
    this.online = false,
    this.funded = false,
    this.soon = false,
    this.closed = false,
    this.mine = false,
  });

  final String query;
  final String? kind;
  final String? country;
  final String? topic;
  final String? program;
  final bool online;
  final bool funded;

  /// Closes within 7 days.
  final bool soon;

  /// Also show the ones that have closed.
  final bool closed;

  /// Only the person's own interests, best match first.
  final bool mine;

  /// How many filters are on, the search box aside.
  int get count => [kind != null, country != null, topic != null, program != null, online, funded, soon, closed, mine].where((on) => on).length;

  // A function, so that a filter can also be set back to null.
  Filters copyWith({
    String? query,
    String? Function()? kind,
    String? Function()? country,
    String? Function()? topic,
    String? Function()? program,
    bool? online,
    bool? funded,
    bool? soon,
    bool? closed,
    bool? mine,
  }) => Filters(
    query: query ?? this.query,
    kind: kind == null ? this.kind : kind(),
    country: country == null ? this.country : country(),
    topic: topic == null ? this.topic : topic(),
    program: program == null ? this.program : program(),
    online: online ?? this.online,
    funded: funded ?? this.funded,
    soon: soon ?? this.soon,
    closed: closed ?? this.closed,
    mine: mine ?? this.mine,
  );

  /// The same form as the site's address, so a saved search works in both.
  static Filters fromParams(String params) {
    final p = Uri.splitQueryString(params);
    String? value(String key) => (p[key] ?? '').isEmpty ? null : p[key];
    final country = value('country');
    return Filters(
      query: p['q'] ?? '',
      kind: value('kind'),
      country: country == _online ? null : country,
      online: country == _online,
      topic: value('topic'),
      program: value('program'),
      funded: p['funded'] == '1',
      soon: p['soon'] == '1',
      closed: p['closed'] == '1',
      mine: p['mine'] == '1',
    );
  }

  String toParams() => Uri(
    queryParameters: {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      'program': ?program,
      'kind': ?kind,
      if (online || country != null) 'country': online ? _online : country!,
      'topic': ?topic,
      if (soon) 'soon': '1',
      if (funded) 'funded': '1',
      if (closed) 'closed': '1',
      if (mine) 'mine': '1',
    },
  ).query;

  /// "Təlim kursu, Almaniya"
  String get title => [
    if (query.trim().isNotEmpty) query.trim(),
    ?program,
    ?kinds[kind],
    if (online) 'Onlayn',
    ?country,
    ?topics[topic],
    if (funded) 'xərclər qarşılanır',
    if (soon) '7 gün içində bağlanır',
    if (mine) 'mənə uyğun',
  ].join(', ');

  /// The matching ones, nearest deadline first and closed ones at the end.
  List<Opportunity> apply(Iterable<Opportunity> all, DateTime now, {List<String> interests = const []}) {
    // Every word has to match, in any order: "italiya mübadilə".
    final words = plain(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final found = [
      for (final o in all)
        if (_matches(o, daysUntil(o.deadline, now)) &&
            (!mine || interests.isEmpty || o.interests.any(interests.contains)) &&
            (words.isEmpty || _hasAll(o, words)))
          o,
    ];
    return sortByDeadline(found, now);
  }

  bool _matches(Opportunity o, int days) =>
      (closed || days >= 0) &&
      (!soon || (days >= 0 && days <= 7)) &&
      (!funded || o.fullyFunded) &&
      (!online || o.isOnline) &&
      (kind == null || o.kind == kind) &&
      (country == null || o.country == country) &&
      (topic == null || o.interests.contains(topic)) &&
      (program == null || o.program == program);

  static bool _hasAll(Opportunity o, Iterable<String> words) {
    final text = plain(
      [
        o.title, o.program, o.organizer, o.country, o.city, o.description, //
        if (o.isOnline) 'onlayn online',
        kinds[o.kind] ?? '',
        for (final id in o.interests) topics[id] ?? id,
      ].join(' '),
    );
    return words.every(text.contains);
  }
}

List<Opportunity> sortByDeadline(Iterable<Opportunity> list, DateTime now) {
  int compare(Opportunity a, Opportunity b) {
    final aClosed = daysUntil(a.deadline, now) < 0;
    final bClosed = daysUntil(b.deadline, now) < 0;
    if (aClosed != bClosed) return aClosed ? 1 : -1;
    // The most recently closed first.
    final byDate = aClosed ? b.deadline.compareTo(a.deadline) : a.deadline.compareTo(b.deadline);
    return byDate != 0 ? byDate : a.title.compareTo(b.title);
  }

  return list.toList()..sort(compare);
}

/// How the site's address says "online".
const _online = '__online__';

const _plain = {'ə': 'e', 'ı': 'i', 'ö': 'o', 'ü': 'u', 'ğ': 'g', 'ş': 's', 'ç': 'c'};

/// Lower case without Azerbaijani marks, so "italiya", "İtaliya" and "ITALIYA" are the same word.
String plain(String s) => s.replaceAll(RegExp('[İI]'), 'i').toLowerCase().replaceAllMapped(RegExp('[əıöüğşç]'), (m) => _plain[m[0]]!);
