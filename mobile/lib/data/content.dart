import 'dart:convert';

import 'details.dart';

/// Texts and lists shared with the site, copied from it by tool/content.mjs.
class Content {
  Content._(Map<String, dynamic> j)
    : guides = [for (final g in j['guides'] as List) Guide._(g as Map<String, dynamic>)],
      programs = [for (final p in j['programs'] as List) ProgramInfo._(p as Map<String, dynamic>)],
      localPrograms = [for (final p in (j['local'] as Map)['programs'] as List) LocalProgram._(p as Map<String, dynamic>)],
      localChecked = DateTime.parse((j['local'] as Map)['checked'] as String),
      answers = [for (final a in j['answers'] as List) Answer._(a as Map<String, dynamic>)],
      questions = [
        for (final q in (j['quiz'] as Map)['questions'] as List) (question: (q as Map)['question'] as String, answers: (q['answers'] as List).cast<String>()),
      ],
      volunteers = [for (final t in (j['quiz'] as Map)['types'] as List) VolunteerType._(t as Map<String, dynamic>)],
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

  /// Volunteering programmes in Azerbaijan, also those that take nobody now.
  final List<LocalProgram> localPrograms;

  /// The day their facts were checked.
  final DateTime localChecked;
  final List<Answer> answers;

  /// The test "Sən hansı könüllüsən?": the n-th answer stands for the n-th type.
  final List<({String question, List<String> answers})> questions;
  final List<VolunteerType> volunteers;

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

/// A volunteering programme in Azerbaijan (src/content/local.ts).
class LocalProgram {
  LocalProgram._(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      aka = (j['aka'] as List).cast(),
      organizer = j['organizer'] as String,
      status = j['status'] as String,
      deadline = DateTime.tryParse(j['deadline'] as String? ?? ''),
      season = j['season'] as String? ?? '',
      tagline = j['tagline'] as String,
      city = j['city'] as String,
      regions = j['regions'] as String? ?? '',
      online = j['online'] as bool,
      interests = (j['interests'] as List).cast(),
      url = j['url'] as String,
      infoUrl = j['info_url'] as String? ?? j['url'] as String,
      details = Details(
        intro: j['about'] as String,
        parts: [
          for (final (title, key, numbered) in const [
            (Details.requirementsTitle, 'requirements', false),
            ('Sənədlər', 'documents', false),
            ('Seçim mərhələləri', 'steps', true),
            ('Könüllü nə qazanır', 'benefits', false),
          ])
            if ((j[key] as List).isNotEmpty) (title: title, items: (j[key] as List).cast<String>(), numbered: numbered),
        ],
        note: j['note'] as String? ?? '',
      );
  final String id;

  /// The same as the programme of its opening.
  final String name;

  /// What people also call it, for questions in the chat.
  final List<String> aka;
  final String organizer;

  /// open, rolling (takes applications all the time), check (there is a page to apply on, but nothing
  /// that shows people are taken now) or closed.
  final String status;

  /// The last day of the round, when it is open.
  final DateTime? deadline;

  /// When the rounds were, for those that are closed now.
  final String season;
  final String tagline;

  /// Empty when it runs in more than one place; those are in [regions], when they are named.
  final String city;
  final String regions;
  final bool online;
  final List<String> interests;

  /// The page to apply on, or the one to follow while it is closed.
  final String url;
  final String infoUrl;
  final Details details;

  (int, int?)? get ages => agesIn(details.requirements);
  String get place => online ? 'Onlayn' : (city.isNotEmpty ? city : (regions.isEmpty ? 'Bütün ölkə' : 'Bakı və rayonlar'));

  /// Not the organiser's own page: a portal that repeats its announcements.
  static bool isPortal(String url) => RegExp(r'^https://(www\.)?(edumap|careerbridge|inkishaf|azertag)\.az/').hasMatch(url);

  /// Takes applications on [today].
  bool accepts(DateTime today) => status == 'rolling' || (status == 'open' && !deadline!.isBefore(DateTime(today.year, today.month, today.day)));
}

/// A ready answer about using Openly.
class Answer {
  Answer._(Map<String, dynamic> j) : keywords = (j['keywords'] as List).cast(), question = j['question'] as String, answer = j['answer'] as String;
  final List<String> keywords;
  final String question;
  final String answer;
}

class VolunteerType {
  VolunteerType._(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      line = j['line'] as String,
      text = j['text'] as String,
      kinds = (j['kinds'] as List).cast(),
      topics = (j['topics'] as List).cast();
  final String id;
  final String name;

  /// For the shared picture.
  final String line;
  final String text;
  final List<String> kinds;
  final List<String> topics;
}

class Place {
  const Place(this.lat, this.lng, this.code);
  final double lat;
  final double lng;

  /// ISO code, for the flag.
  final String code;

  String get flag => String.fromCharCodes([for (final c in code.codeUnits) 0x1F1E6 + c - 0x41]);
}
