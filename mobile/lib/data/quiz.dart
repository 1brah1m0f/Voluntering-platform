import 'content.dart';
import 'filters.dart';
import 'model.dart';

/// The type chosen most often; of equal ones, the first chosen.
VolunteerType volunteerType(List<int> answers) {
  final counts = <int, int>{};
  for (final a in answers) {
    counts[a] = (counts[a] ?? 0) + 1;
  }
  var best = answers.first;
  for (final MapEntry(key: a, value: n) in counts.entries) {
    if (n > counts[best]!) best = a;
  }
  return Content.all.volunteers[best];
}

/// Open openings like this type, the closest first.
List<Opportunity> openingsFor(VolunteerType type, Iterable<Opportunity> open, DateTime now) {
  int score(Opportunity o) =>
      (type.kinds.contains(o.kind) || (type.id == 'digital' && o.isOnline) ? 4 : 0) + o.interests.where(type.topics.contains).length + (o.fullyFunded ? 1 : 0);
  final list = sortByDeadline(open, now);
  final place = {for (final (i, o) in list.indexed) o: i};
  return list.where((o) => score(o) > 1).toList()..sort((a, b) => score(a) != score(b) ? score(b) - score(a) : place[a]! - place[b]!);
}
