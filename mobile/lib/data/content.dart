import 'dart:convert';

/// Texts and lists shared with the site, copied from it by tool/content.mjs.
class Content {
  Content._(Map<String, dynamic> j)
    : guides = [for (final g in j['guides'] as List) Guide._(g as Map<String, dynamic>)],
      programs = [for (final p in j['programs'] as List) ProgramInfo._(p as Map<String, dynamic>)],
      answers = [for (final a in j['answers'] as List) Answer._(a as Map<String, dynamic>)],
      roadmap = [for (final p in j['roadmap'] as List) RoadmapPhase._(p as Map<String, dynamic>)],
      fields = (j['fields'] as Map).cast(),
      levels = (j['levels'] as Map).cast(),
      countries = (j['countries'] as List).cast(),
      places = {
        for (final MapEntry(:key, :value) in (j['places'] as Map<String, dynamic>).entries)
          if (value case [final num lat, final num lng, final String code]) key: Place(lat.toDouble(), lng.toDouble(), code),
      };

  static late Content _loaded;
  static Content get all => _loaded;
  static void load(String text) => _loaded = Content._(jsonDecode(text) as Map<String, dynamic>);

  final List<Guide> guides;
  final List<ProgramInfo> programs;
  final List<Answer> answers;
  final List<RoadmapPhase> roadmap;

  /// Fields and levels of study, by the ids used in the database.
  final Map<String, String> fields;
  final Map<String, String> levels;

  /// To choose from in forms.
  final List<String> countries;
  final Map<String, Place> places;

  Guide? guide(String slug) => guides.where((g) => g.slug == slug).firstOrNull;
  ProgramInfo? program(String name) => programs.where((p) => p.name == name).firstOrNull;
}

class Guide {
  Guide._(Map<String, dynamic> j)
    : slug = j['slug'] as String,
      minutes = j['minutes'] as int,
      kinds = (j['kinds'] as List).cast(),
      title = j['title'] as String,
      summary = j['summary'] as String,
      links = [for (final l in j['links'] as List) (label: (l as Map)['label'] as String, url: l['href'] as String)],
      sections = [for (final s in j['sections'] as List) (title: (s as Map)['h'] as String, paragraphs: (s['p'] as List).cast<String>())];
  final String slug;
  final int minutes;
  final List<String> kinds;
  final String title;
  final String summary;
  final List<({String label, String url})> links;
  final List<({String title, List<String> paragraphs})> sections;
}

class ProgramInfo {
  ProgramInfo._(Map<String, dynamic> j)
    : slug = j['slug'] as String,
      name = j['name'] as String,
      url = j['href'] as String,
      tagline = j['tagline'] as String,
      about = j['about'] as String,
      who = j['who'] as String,
      costs = j['costs'] as String;
  final String slug;
  final String name;
  final String url;
  final String tagline;
  final String about;
  final String who;
  final String costs;
}

/// A ready answer about using Openly.
class Answer {
  Answer._(Map<String, dynamic> j)
    : keywords = (j['keywords'] as List).cast(),
      question = j['question'] as String,
      answer = j['answer'] as String,
      page = j['to'] as String?,
      pageLabel = j['label'] as String?;
  final List<String> keywords;
  final String question;
  final String answer;

  /// Address of the site's page; the app opens its own page for it.
  final String? page;
  final String? pageLabel;
}

class RoadmapPhase {
  RoadmapPhase._(Map<String, dynamic> j)
    : when = j['when'] as String,
      title = j['title'] as String,
      steps = [for (final s in j['steps'] as List) (id: (s as Map)['id'] as String, title: s['title'] as String, text: s['text'] as String)];
  final String when;
  final String title;
  final List<({String id, String title, String text})> steps;
}

class Place {
  const Place(this.lat, this.lng, this.code);
  final double lat;
  final double lng;

  /// ISO code, for the flag.
  final String code;

  String get flag => String.fromCharCodes([for (final c in code.codeUnits) 0x1F1E6 + c - 0x41]);
}
