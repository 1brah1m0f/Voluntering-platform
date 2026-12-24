/// A list inside the text of an opening.
typedef Part = ({String title, List<String> items, bool numbered});

/// The text of an opening, with its lists taken apart as on the site (src/app/details.ts): a line that
/// ends with a colon, then one line for each point, with an empty line between the parts.
class Details {
  const Details({this.intro = '', this.parts = const [], this.note = ''});

  factory Details.of(String text) {
    final intro = <String>[];
    final note = <String>[];
    final parts = <Part>[];
    for (final block in text.split(RegExp(r'\n{2,}'))) {
      final lines = [
        for (final line in block.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ];
      if (lines.isEmpty) continue;
      final points = lines.skip(1);
      if (lines.first.endsWith(':') && points.isNotEmpty && points.every(_point.hasMatch)) {
        parts.add((
          title: lines.first.substring(0, lines.first.length - 1),
          items: [for (final p in points) p.replaceFirst(_point, '')],
          numbered: points.first.startsWith(RegExp(r'\d')),
        ));
      } else {
        (parts.isEmpty ? intro : note).add(block.trim());
      }
    }
    return Details(intro: intro.join('\n\n'), parts: parts, note: note.join('\n\n'));
  }

  static const requirementsTitle = 'Minimum şərtlər';
  static final _point = RegExp(r'^(?:•|\d+\.)\s+');

  final String intro;
  final List<Part> parts;

  /// What follows the lists, such as when the facts were checked.
  final String note;

  List<String> get requirements => parts.where((p) => p.title == requirementsTitle).firstOrNull?.items ?? const [];
}

/// The age limit that a list of requirements names: "18–29 yaş", "Ən azı 18 yaş", "Ən çoxu 35 yaş" (then
/// the lower one is 0).
(int, int?)? agesIn(Iterable<String> requirements) {
  for (final item in requirements) {
    if (RegExp(r'(\d{2})\s*[–-]\s*(\d{2})\s*yaş').firstMatch(item) case final m?) return (int.parse(m[1]!), int.parse(m[2]!));
    if (RegExp(r'ən azı\s+(\d{2})\s*yaş', caseSensitive: false).firstMatch(item) case final m?) return (int.parse(m[1]!), null);
    if (RegExp(r'ən çoxu\s+(\d{2})\s*yaş', caseSensitive: false).firstMatch(item) case final m?) return (0, int.parse(m[1]!));
  }
  return null;
}

/// "18–29 yaş", "16+ yaş", "35 yaşadək"
String ageText((int, int?) range) => switch (range) {
  (0, final max?) => '$max yaşadək',
  (final min, null) => '$min+ yaş',
  (final min, final max?) => '$min–$max yaş',
};
