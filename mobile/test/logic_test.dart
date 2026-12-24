import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:openly/data/backend.dart';
import 'package:openly/data/chat.dart';
import 'package:openly/data/content.dart';
import 'package:openly/data/dates.dart';
import 'package:openly/data/details.dart';
import 'package:openly/data/documents.dart';
import 'package:openly/data/filters.dart';
import 'package:openly/data/local.dart';
import 'package:openly/data/model.dart';
import 'package:openly/data/person.dart';
import 'package:openly/data/quiz.dart';
import 'package:openly/data/reminders.dart';
import 'package:openly/data/section.dart';
import 'package:openly/data/world.dart';
import 'package:openly/ui/ai_pages.dart';
import 'package:openly/ui/story.dart';

import 'fakes.dart';

void main() {
  final all = [for (final r in sampleRows) Opportunity.fromJson(r)!];
  List<String> ids(Filters f) => [for (final o in f.apply(all, today)) o.id];

  group('dates', () {
    test('days until a deadline', () {
      expect(daysUntil(DateTime(2026, 12, 23), today), 0);
      expect(daysUntil(DateTime(2026, 12, 26), today), 3);
      expect(daysUntil(DateTime(2026, 12, 22), today), -1);
      // The clocks change in between.
      expect(daysUntil(DateTime(2027, 4, 1), DateTime(2027, 3, 1, 23, 59)), 31);
    });
    test('ranges', () {
      expect(formatRange(DateTime(2027, 2), DateTime(2027, 2, 9)), '1–9 fevral 2027');
      expect(formatRange(DateTime(2027, 1, 28), DateTime(2027, 2, 3)), '28 yanvar 2027 – 3 fevral 2027');
      expect(formatRange(null, DateTime(2027, 2, 3)), '3 fevral 2027');
      expect(formatRange(null, null), '');
    });
  });

  group('rows', () {
    test('a broken row is skipped, unknown values fall back', () {
      expect(Opportunity.fromJson({'id': 'x', 'title': 'Y'}), isNull);
      expect(Opportunity.fromJson({'id': 'x', 'title': 'Y', 'deadline': 'soon'}), isNull);
      final o = Opportunity.fromJson({'id': 'x', 'title': 'Y', 'deadline': '2027-01-01', 'kind': 'new', 'costs': null, 'interests': null})!;
      expect((o.kind, o.costs, o.place), ('other', 'unknown', ''));
      expect(o.interests, isEmpty);
    });
  });

  group('filters', () {
    test('open ones by deadline, closed ones only on request and last', () {
      expect(ids(const Filters()), ['b', 'a', 'c', 'd']);
      expect(ids(const Filters(closed: true)), ['b', 'a', 'c', 'd', 'old']);
    });
    test('search ignores Azerbaijani marks, case and word order', () {
      for (final q in ['italiya', 'İTALİYA', 'ITALIYA', 'kursu italiya', 'reqemsal']) {
        expect(ids(Filters(query: q)), ['a'], reason: q);
      }
      expect(ids(const Filters(query: 'ekologiya mubadile')), ['b']);
      expect(ids(const Filters(query: 'onlayn')), ['c']);
      expect(ids(const Filters(query: 'yoxdur belə')), isEmpty);
    });
    test('each filter', () {
      expect(ids(const Filters(soon: true)), ['b', 'a', 'c']);
      expect(ids(const Filters(funded: true)), ['b', 'a']);
      expect(ids(const Filters(online: true)), ['c']);
      expect(ids(const Filters(country: 'Gürcüstan')), ['b']);
      expect(ids(const Filters(topic: 'digital')), ['a']);
      expect(ids(const Filters(program: 'Pivotal Research')), ['d']);
      expect(ids(const Filters(kind: 'training', funded: true)), ['a']);
      expect(const Filters(kind: 'training', funded: true, query: 'x').count, 2);
      expect(const Filters(kind: 'training').copyWith(kind: () => null).count, 0);
    });
  });

  group('reminders', () {
    test('7, 3 and 1 day before, at 10, only in the future', () {
      final plan = planReminders(all.where((o) => o.id == 'a' || o.id == 'd'), today);
      expect(
        [for (final r in plan) (r.opportunityId, r.at)],
        [
          // "3 days before" was this morning.
          ('a', DateTime(2026, 12, 25, 10)),
          ('d', DateTime(2027, 1, 13, 10)),
          ('d', DateTime(2027, 1, 17, 10)),
          ('d', DateTime(2027, 1, 19, 10)),
        ],
      );
      expect(plan.first.title, 'Sabah bağlanır');
    });
  });

  group('fits the person', () {
    final a = all.firstWhere((o) => o.id == 'a');
    test('score, reasons and age', () {
      final p = Profile({
        'interests': ['digital'],
        'country': 'Azərbaycan',
        'prefs': {
          'kinds': ['training'],
          'destinations': ['İtaliya'],
          'birth_year': 2005,
        },
      });
      final m = matchScore(a, p);
      expect(m.score, 90);
      expect(m.reasons.first, 'maraqların');
      expect(ageFit(a, 2005), AgeFit.ok);
      expect(ageFit(a, 2012), AgeFit.young);
      expect(
        matchScore(
          a,
          Profile({
            'interests': ['digital'],
            'prefs': {'birth_year': 2012},
          }),
        ).score,
        20,
      );
    });
    test('steps before applying and before the trip', () {
      expect(checklistFor(a, accepted: false).keys, ['cv', 'letter', 'passport', 'sending_org', 'form']);
      expect(checklistFor(a, accepted: true).keys, ['infopack', 'visa', 'insurance', 'tickets', 'youthpass']);
    });
    test('a saved search has the same form as on the site', () {
      const f = Filters(query: 'yay məktəbi', kind: 'training', country: 'İtaliya', soon: true);
      final back = Filters.fromParams(f.toParams());
      expect((back.query, back.kind, back.country, back.soon, back.online), ('yay məktəbi', 'training', 'İtaliya', true, false));
      expect(Filters.fromParams('country=__online__&funded=1').online, isTrue);
    });
  });

  group('the chat without the AI', () {
    setUpAll(() => Content.load(File('assets/content.json').readAsStringSync()));
    final open = all.where((o) => o.id != 'old').toList();
    Reply ask(
      String q, {
      Wish before = const Wish(),
      Opportunity? about,
      int turn = 0,
      List<String> shown = const [],
      Map<String, SavedEntry> saved = const {},
      Profile? profile,
    }) => answerFromList(Asked(q, open: open, now: today, before: before, about: about, turn: turn, shown: shown, saved: saved, profile: profile));

    test('similar questions find the same openings', () {
      for (final (questions, found) in [
        (['İtaliyada nə var?', 'italiyadan hansı fürsətlər var', 'Romada nəsə var?', 'Italiya'], ['a']),
        (['gurcustana getmek isteyirem', 'Gürcüstandan hansı fürsətlər var?', 'Tbilisi'], ['b']),
        (['Könüllülük proqramları', 'konulluluk var?', 'könülü olmaq istəyirəm'], ['d']),
        (['ekologiyaya aid mübadilə', 'təbiət'], ['b']),
        (['fevralda hansı təlimlər var', 'Fevral ayında nə var?'], ['a']),
        (['Pulsuz hansılardır?', 'Xərcləri tam qarşılananlar', 'ödənişsiz proqramlar', 'hansılar pulsuzdur'], ['b', 'a']),
        (['Pullu hansılardır?', 'ödənişli olanlar', 'öz hesabıma olanlar hansılardır, öz hesabına'], ['c']),
        (['Onlayn nə var?', 'evdən qoşula biləcəyim'], ['c']),
        (['Bu həftə nə bağlanır?', 'tezliklə bağlananlar', 'ən yaxın son tarix'], ['b', 'a', 'c']),
        (['BMT', 'tərcümə'], ['c']),
        (['Avropada nə var?'], ['a']),
        (['xaricdə nə var'], ['b', 'a']),
        (['Bakıda nə var?', 'Azərbaycanda nə var'], ['d']),
        (['Hansı fürsətlər var?', 'neçə fürsət var'], ['b', 'a', 'c', 'd']),
      ]) {
        for (final q in questions) {
          final reply = ask(q);
          expect(reply.line.ids, found, reason: q);
          expect(reply.sure, isTrue, reason: q);
        }
      }
      // Training usually starts at 18, exchanges at 13.
      expect(ask('16 yaşım var').line.ids, allOf(contains('b'), isNot(contains('a'))));
    });

    test('the words change each time, the facts do not', () {
      for (final q in ['Bu həftə nə bağlanır?', 'İtaliyada nə var?', 'Neçə fürsət var?', 'Salam', 'Viza üçün nə lazımdır?']) {
        final said = {for (var turn = 0; turn < 4; turn++) ask(q, turn: turn).line.text};
        expect(said.length, greaterThan(1), reason: q);
      }
      expect({for (var turn = 0; turn < 3; turn++) ask('İtaliyada nə var?', turn: turn).line.ids.join()}, {'a'});
    });

    test('goes on from the last question', () {
      final first = ask('Təlim kursları');
      expect(first.line.ids, ['a']);
      expect(ask('Bəs mübadilə?', before: first.wish).line.ids, ['b']);
      expect(ask('Bəs onlayn?', before: ask('BMT').wish).line.ids, ['c']);
      final week = ask('Bu həftə nə bağlanır?');
      expect(ask('başqa nə var', before: week.wish, shown: ['b', 'a']).line.ids, ['c']);
      expect(ask('başqa', before: week.wish, shown: ['b', 'a', 'c']).line.text, contains('başqası yoxdur'));
    });

    test('recommends what suits the person, and says why', () {
      final p = Profile({
        'interests': ['environment'],
        'prefs': {'birth_year': 2005},
      });
      final reply = ask('Mənə nə uyğundur?', profile: p);
      expect(reply.line.ids, ['b']);
      expect(reply.line.text, allOf(contains('Ekologiya üzrə gənclər mübadiləsi'), contains('maraqlarına uyğundur')));
      // Not what is on the list already, and not the same one again.
      expect(ask('Mənə nə uyğundur?', profile: p, saved: {'b': const SavedEntry()}).line.ids, isNot(['b']));
      expect(ask('mənə nə tövsiyə edirsən', profile: p, shown: ['b']).line.ids, isNot(['b']));
      expect(ask('Mənə nə uyğundur?').line.text, contains('Profilində maraqlarını seçsən'));
      expect(ask('İtaliyada mənə nə uyğundur?', profile: p).line.ids, ['a']);
    });

    test('knows the person\'s own list', () {
      final reply = ask(
        'Siyahımda nə var?',
        saved: {
          'a': const SavedEntry(checklist: ['cv']),
          'c': const SavedEntry(status: 'applied'),
        },
      );
      expect(reply.line.ids, ['a', 'c']);
      expect(reply.line.text, allOf(contains('2 açıq fürsət'), contains('1 müraciət edilib'), contains('Qalan addımlar: 4')));
      expect(ask('nə saxlamışam').line.text, contains('Siyahın hələ boşdur'));
    });

    test('says when there is nothing, and shows the nearest', () {
      final none = ask('İtaliyada könüllülük');
      expect(none.line.text, contains('Tam belə fürsət hazırda yoxdur (italiyada, könüllülük)'));
      expect(none.line.ids, ['a']);
      expect(ask('Yaponiyada nə var?').line.text, contains('Hazırda belə açıq fürsət yoxdur (yaponiyada)'));
      expect(ask('Kvant fizikası çətindir?').sure, isFalse);
    });

    test('knows how things work, and the facts of one opening', () {
      expect(ask('Motivasiya məktubunu necə yazım?').line.guide, 'motivation-letter');
      expect(ask('Viza üçün nə lazımdır?').line.guide, 'visa-documents');
      expect(ask('Göndərən təşkilat nədir?').line.guide, 'sending-organisation');
      expect(ask('Erasmus+ nədir?').line.text, contains('gənclər və idman proqramı'));
      expect(ask('CV-də nələr olmalıdır?').line.text, contains('təhsilin'));
      expect(ask('Openly pulsuzdur?').line.text, contains('pulsuzdur'));
      final a = all.firstWhere((o) => o.id == 'a');
      for (final (q, said) in [
        ('Son tarix nə vaxtdır?', '26 dekabr 2026'),
        ('Xərcləri kim qarşılayır?', 'tam qarşılanır'),
        ('Yaş həddi var?', '18 və yuxarı'),
        ('Neçə gün çəkir?', '9 gün'),
        ('Harada olacaq?', 'Roma'),
        ('Necə müraciət edim?', 'Test təşkilatı'),
      ]) {
        final reply = ask(q, about: a);
        expect((reply.line.text.contains(said), reply.sure), (true, true), reason: '$q: ${reply.line.text}');
      }
      expect(ask('Otaqda neçə nəfər olacaq, vegetarian yemək var?', about: a).sure, isFalse);
      expect(ask('Koordinator olmaq').line.ids, ['d']);
    });

    test('suggests only what has an answer, and not always the same', () {
      expect(suggestions(const [], today).first, 'Motivasiya məktubunu necə yazım?');
      final seen = <String>{};
      for (var turn = 0; turn < 12; turn++) {
        final list = suggestions(open, today, turn: turn).toList();
        expect(list.toSet().length, list.length);
        seen.addAll(list.take(3));
      }
      expect(seen.length, greaterThan(6));
      for (final q in suggestions(open, today)) {
        final reply = ask(q);
        expect(reply.sure, isTrue, reason: q);
        expect(reply.line.text, isNot(contains('yoxdur')), reason: q);
      }
    });

    test('names of places get the right ending', () {
      expect(
        [
          for (final c in ['Türkiyə', 'İtaliya', 'ABŞ', 'Polşa', 'Gürcüstan', 'İsveçrə']) inPlace(c),
        ],
        [
          'Türkiyədə', 'İtaliyada', 'ABŞ-da', 'Polşada', 'Gürcüstanda', 'İsveçrədə', //
        ],
      );
    });

    test('a message survives being kept on the phone', () {
      const line = ChatLine('Salam', ids: ['a'], next: ['Bəs?'], source: 'x', guide: 'g');
      final back = ChatLine.fromJson(jsonDecode(jsonEncode(line)))!;
      expect((back.text, back.mine, back.ids.single, back.next.single, back.source, back.guide), ('Salam', false, 'a', 'Bəs?', 'x', 'g'));
      expect(ChatLine.fromJson('broken'), isNull);
    });
  });

  test('documents keep safe and different names', () {
    final folder = Directory.systemTemp.createTempSync('shelf');
    final phone = MemoryStore();
    final shelf = Shelf(folder, phone);
    final bytes = Uint8List.fromList([1, 2, 3]);
    shelf
      ..add(DocKind.passport, 'IMG 1.jpg', bytes)
      ..add(DocKind.cv, 'Aysel CV.pdf', bytes)
      ..add(DocKind.cv, 'Aysel CV.pdf', bytes)
      ..add(DocKind.other, '../../kept/a:b?.pdf', bytes)
      ..add(DocKind.other, '...', bytes);
    expect([for (final d in shelf.all) d.name], ['Aysel CV 2.pdf', 'Aysel CV.pdf', 'IMG 1.jpg', 'Sənəd', 'kept a b.pdf']);
    expect(folder.listSync(), hasLength(5));
    shelf.rename(shelf.all.firstWhere((d) => d.kind == DocKind.passport), 'Pasport');
    expect(shelf.all.firstWhere((d) => d.kind == DocKind.passport).name, 'Pasport.jpg');
    shelf.remove(shelf.all.first);
    // The kinds are remembered after a restart.
    expect([for (final d in Shelf(folder, phone).all) d.kind], [DocKind.cv, DocKind.passport, DocKind.other, DocKind.other]);
    folder.deleteSync(recursive: true);
  });

  test('a document is under its kind at once, before the phone has written it down', () async {
    final folder = Directory.systemTemp.createTempSync('shelf');
    final phone = FileStore(Directory('${folder.path}/kept'));
    final shelf = Shelf(Directory('${folder.path}/documents'), phone);
    final doc = shelf.add(DocKind.cv, 'CV.pdf', Uint8List(1));
    expect(shelf.all.single.kind, DocKind.cv);
    shelf.rename(doc, 'Aysel');
    expect((shelf.all.single.name, shelf.all.single.kind), ('Aysel.pdf', DocKind.cv));
    await phone.written;
    expect(Shelf(Directory('${folder.path}/documents'), phone).all.single.kind, DocKind.cv);
    folder.deleteSync(recursive: true);
  });

  test('the test finds the type, and openings like it', () {
    Content.load(File('assets/content.json').readAsStringSync());
    expect(Content.all.questions.every((q) => q.answers.length == Content.all.volunteers.length), isTrue);
    expect(volunteerType([0, 1, 1, 2, 3]).id, 'maker');
    expect(volunteerType([4, 0, 0, 4, 2]).id, 'digital');
    final open = all.where((o) => o.id != 'old');
    expect([for (final t in Content.all.volunteers.take(3)) openingsFor(t, open, today).first.id], ['b', 'd', 'a']);
    expect(openingsFor(Content.all.volunteers.last, open, today).first.id, 'c');
  });

  group('a programme without a deadline', () {
    setUpAll(() => Content.load(File('assets/content.json').readAsStringSync()));
    final o = Opportunity.fromJson(alwaysOpenRow)!;
    test('its text has the requirements as a list', () {
      final d = Details.of(o.description);
      expect(d.intro, 'Könüllülər parklarda ağac əkir.');
      expect(d.requirements, ['14–35 yaş', 'Azərbaycan vətəndaşı']);
      expect([for (final p in d.parts) (p.title, p.items.length, p.numbered)], [('Minimum şərtlər', 2, false), ('Sənədlər', 1, false), ('Seçim mərhələləri', 2, true)]);
      expect(d.note, startsWith('Məlumat 24 dekabr'));
      // Other openings have no lists; a colon alone makes none.
      final plain = Details.of('Təlim üç gün çəkir. Mövzular:\nliderlik və ünsiyyət\n\nYol xərci qaytarılır.');
      expect(plain.parts, isEmpty);
      expect(plain.note, '');
      expect(plain.intro, contains('Yol xərci'));
    });
    test('ages come from the requirements', () {
      expect((o.ages, o.statedAges), ((14, 35), (14, 35)));
      expect(agesIn(['Ünsiyyət bacarığı', 'Ən azı 16 yaş']), (16, null));
      expect(agesIn(['Həftədə ən azı 3 gün', '18-29 yaş']), (18, 29));
      expect(agesIn(['Ali təhsil']), isNull);
      expect(agesIn(['Ən çoxu 35 yaş']), (0, 35));
      expect([for (final r in [(14, 35), (16, null), (0, 35)]) ageText(r)], ['14–35 yaş', '16+ yaş', '35 yaşadək']);
      final year = DateTime.now().year;
      expect(ageFit(o, year - 20), AgeFit.ok);
      expect(ageFit(o, year - 12), AgeFit.young);
      expect(ageFit(o, year - 50), AgeFit.old);
    });
    test('says so instead of a far date', () {
      expect(o.alwaysOpen, isTrue);
      expect(daysLeft(daysUntil(o.deadline, today)), 'Daimi qəbul');
      expect(planReminders([o], today), isEmpty);
      expect(Story.about(o, today).first.name, 'Bu proqram var');
    });
    test('the chat knows it', () {
      Reply ask(String q, {Opportunity? about, int turn = 0, List<Opportunity>? open}) =>
          answerFromList(Asked(q, open: open ?? [...all.where((o) => o.id != 'old'), o], now: today, about: about, turn: turn));
      expect(ask('Son tarix nə vaxtdır?', about: o).line.text, 'Son tarix yoxdur, istənilən vaxt müraciət edə bilərsən.');
      expect(ask('Şərtləri nədir?', about: o).line.text, 'Minimum şərtlər: 14–35 yaş; Azərbaycan vətəndaşı.');
      expect(ask('Yaş həddi var?', about: o).line.text, contains('14–35'));
      expect(ask('Azərbaycanda nə var?').line.ids, ['d', 'local']);
      expect(ask('Dekabrda nə var?').line.ids, isNot(contains('local')));
      for (var turn = 0; turn < 3; turn++) {
        expect(ask('Salam', turn: turn, open: [o]).line.text, isNot(contains('2099')));
        expect(ask('Azərbaycanda nə var?', turn: turn, open: [o]).line.text, isNot(contains('31 dekabr')));
        expect(ask('Mənə nə uyğundur?', turn: turn, open: [o]).line.text, contains('Qəbul daimidir.'));
      }
    });
  });

  group('local programmes', () {
    setUpAll(() => Content.load(File('assets/content.json').readAsStringSync()));
    Reply ask(String q, {List<Opportunity> open = const []}) => answerFromList(Asked(q, open: open, now: today));
    test('say what they ask for', () {
      for (final p in Content.all.localPrograms) {
        expect(p.details.requirements, isNotEmpty, reason: p.id);
        expect(p.status == 'closed', p.season.isNotEmpty, reason: p.id);
      }
    });
    test('are found by name, and by what people call them', () {
      for (final p in Content.all.localPrograms) {
        for (final q in [p.name, '${p.name} şərtləri nədir?']) {
          expect(localIn(q)?.id, p.id, reason: q);
        }
      }
      for (final (q, id) in [
        ('DOST könüllüsü olmaq istəyirəm', 'genc-dost'),
        ('F1-də könüllü olmaq olar?', 'formula-1-konulluleri'),
        ('gömrükdə könüllü', 'konullu-gomrukcu'),
        ('Qızıl Ayparaya necə qoşulum?', 'qizil-aypara-konulluleri'),
        ('IDEA necədir?', 'idea-konulluleri'),
      ]) {
        expect(localIn(q)?.id, id, reason: q);
      }
      for (final q in ['Dostumla birlikdə könüllü ola bilərəm?', 'Yaxşı idea var?', 'Naxçıvanda nə var?', 'İdman üzrə könüllülük', 'Azərbaycanda nə var?']) {
        expect(localIn(q), isNull, reason: q);
      }
    });
    test('the chat tells what a closed one asks for', () {
      final line = ask('Metroda könüllü olmaq olar?').line;
      expect(line.local, 'metro-konulluleri');
      expect(line.text, allOf(contains('Qəbul hazırda bağlıdır.'), contains('17–29 yaş')));
      expect(ChatLine.fromJson(jsonDecode(jsonEncode(line.toJson())))!.local, line.local);
      expect(ask('Turizm könüllüləri').line.text, contains('əvvəlcə dəqiqləşdir'));
    });
  });

  test('stories say only what is true of the opening', () {
    Content.load(File('assets/content.json').readAsStringSync());
    final a = all.firstWhere((o) => o.id == 'a');
    final stories = Story.about(a, today);
    expect([for (final s in stories) s.name], ['Bu proqram var', 'Müraciət etdim', 'Qəbul olundum', 'Gedirəm']);
    expect((stories.last.big, stories.last.headline), ('40', 'gün sonra İtaliyadayam'));
    expect(stories.first.link, endsWith('/o/a'));
    // Closed and online: nothing to announce, nowhere to go.
    expect([for (final s in Story.about(all.firstWhere((o) => o.id == 'old'), today)) s.name], ['Müraciət etdim', 'Qəbul olundum']);
    expect([for (final s in Story.about(all.firstWhere((o) => o.id == 'c'), today)) s.name], isNot(contains('Gedirəm')));
    // Of local programmes only those that take people are announced; anyone who got in can say so.
    for (final p in Content.all.localPrograms) {
      final said = Story.aboutProgram(p, today);
      expect([for (final s in said) s.name], [if (p.accepts(today)) 'Bu proqram var', 'Müraciət etdim', 'Qəbul olundum'], reason: p.id);
      expect(said.last.link, endsWith('/programs/${p.id}'));
    }
  });

  test('the map knows its countries', () {
    World.load(File('assets/world.json').readAsStringSync());
    Content.load(File('assets/content.json').readAsStringSync());
    final world = World.loaded.value!;
    for (final (name, lat, lng) in [('AZ', 40.4, 49.0), ('IT', 41.9, 12.7), ('TR', 39.9, 32.8), ('UA', 45.2, 34.2), ('ZA', -26.2, 28.0), ('LS', -29.5, 28.3)]) {
      expect(world.at(LatLng(lat, lng))?.code, name);
    }
    expect(world.at(const LatLng(43, 35)), isNull, reason: 'the Black Sea');
    // Every country an opening can name has a shape.
    expect(Content.all.places.values.map((p) => p.code).toSet().difference(world.countries.keys.toSet()), isEmpty);
  });

  test('reads the text of a .docx', () {
    const w = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
    final xml = utf8.encode(
      '<w:document $w><w:body><w:p><w:r><w:t>Salam</w:t><w:tab/><w:t>dünya</w:t></w:r></w:p><w:p><w:r><w:t>İkinci</w:t></w:r></w:p></w:body></w:document>',
    );
    final zip = ZipEncoder().encode(Archive()..addFile(ArchiveFile.bytes('word/document.xml', xml)));
    expect(docxText(Uint8List.fromList(zip)), 'Salam\tdünya\nİkinci');
  });

  group('store', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('shows the kept list when there is no internet', () async {
      final phone = MemoryStore();
      expect((await setUpStore(phone: phone)).store.opportunities, hasLength(5));
      final second = await setUpStore(phone: phone, backend: FakeBackend()..offline = true);
      expect(second.store.opportunities, hasLength(5));
      expect(second.store.loadedAt, today);
      expect(second.store.loadError, offlineError.message);
    });

    test('without an account the list and notes stay on the phone and plan reminders', () async {
      final phone = MemoryStore();
      final s = await setUpStore(phone: phone);
      await s.store.save('d');
      await s.store.change(const Change.update(Section.saved, 'd', {'note': 'CV lazımdır'}));
      await s.store.addNote('Pasport', 'mint');
      await pumpEventQueue();
      expect(s.backend.calls, ['rows opportunities']);
      expect(s.reminders.planned, hasLength(3));

      final again = await setUpStore(phone: phone);
      expect(again.store.saved['d']!.note, 'CV lazımdır');
      expect(again.store.notes.single.body, 'Pasport');
      await again.store.setStatus('d', 'applied');
      await pumpEventQueue();
      expect(again.reminders.planned, isEmpty);
    });

    test('signing in moves everything to the account, signing out leaves nothing', () async {
      final phone = MemoryStore();
      final s = await setUpStore(phone: phone);
      s.backend.tables[Section.saved] = [
        {'opportunity_id': 'c', 'status': 'accepted'},
      ];
      await s.store.save('a');
      await s.store.setStatus('a', 'applied');
      await s.store.addNote('Pasport', 'mint');
      await s.store.change(const Change.put(Section.letters, 'a', {'content': 'Dear team'}));
      await s.backend.signIn('aysel@example.com', 'dogru-sifre');
      await pumpEventQueue();
      expect(s.store.saved.keys, unorderedEquals(['a', 'c']));
      expect(s.backend.row(Section.saved, 'a')!['status'], 'applied');
      expect(s.backend.tables[Section.notes]!.single['body'], 'Pasport');
      expect(s.backend.row(Section.letters, 'a')!['content'], 'Dear team');
      expect(s.store.profile!.fullName, 'Aysel Məmmədova');

      await s.backend.signOut();
      await pumpEventQueue();
      expect(s.store.saved, isEmpty);
      expect(s.store.notes, isEmpty);
      expect(s.store.profile, isNull);
      expect((await setUpStore(phone: phone)).store.saved, isEmpty);
    });

    test('changes made without internet are sent later, in order, also after a restart', () async {
      final phone = MemoryStore();
      final backend = FakeBackend()..switchUser('u1');
      final s = await setUpStore(phone: phone, backend: backend);
      backend.offline = true;
      await s.store.save('a');
      await s.store.setStatus('a', 'applied');
      await s.store.addNote('Yolda yazdım', 'sky');
      await s.store.updateProfile({'headline': 'Könüllü'});
      expect(s.store.waiting, 4);
      s.store.dispose();

      final again = await setUpStore(phone: phone, backend: backend);
      expect(again.store.waiting, 4);
      expect(again.store.saved['a']!.status, 'applied');
      backend.offline = false;
      await again.store.refresh();
      expect(again.store.waiting, 0);
      expect(backend.row(Section.saved, 'a')!['status'], 'applied');
      expect(backend.tables[Section.notes]!.single['body'], 'Yolda yazdım');
      expect(again.store.profile!.headline, 'Könüllü');
      expect(again.store.loadError, isNull);
      again.store.dispose();
    });

    test('a refused change is taken back', () async {
      final s = await setUpStore(backend: FakeBackend()..switchUser('u1'));
      s.backend.refused.add(Section.notes);
      await expectLater(s.store.addNote('x', 'sky'), throwsA(isA<AppError>()));
      expect(s.store.notes, isEmpty);
      expect(s.store.waiting, 0);
    });

    test('a deleted account leaves nothing on the phone', () async {
      final phone = MemoryStore();
      final s = await setUpStore(phone: phone, backend: FakeBackend()..switchUser('u1'));
      await s.store.save('a');
      s.store.keep('chat', ['x']);
      await s.store.deleteAccount();
      await pumpEventQueue();
      expect(s.backend.calls, contains('delete account'));
      expect(s.store.signedIn, isFalse);
      expect(s.store.saved, isEmpty);
      expect((phone.read('u1/saved'), phone.read('u1/page/chat'), phone.read('u1/queue')), (null, null, null));
      expect(s.store.opportunities, isNotEmpty);
    });

    test('the phone looks for openings newer than the ones here, on the interests of the person', () async {
      Map<String, dynamic> added(String id, String at) => {...row(id, id, '2027-01-20'), 'created_at': at};
      final backend = FakeBackend(openings: [added('x', '2026-12-20T10:00:00+00:00'), added('y', '2026-12-22T10:00:00+00:00')])
        ..switchUser(
          'u1',
          profile: {
            'interests': ['digital'],
          },
        );
      final s = await setUpStore(backend: backend);
      await pumpEventQueue();
      expect(s.phone.watching!['since'], '2026-12-22T10:00:00+00:00');
      expect(s.phone.watching!['interests'], ['digital']);
      await s.store.setNewOpenings(false);
      await pumpEventQueue();
      expect(s.phone.watching, isNull);
    });

    test('reminders can be switched off, and stay off when the phone refuses', () async {
      final s = await setUpStore();
      await s.store.save('d');
      expect(await s.store.setReminders(false), isTrue);
      await pumpEventQueue();
      expect(s.reminders.planned, isEmpty);
      s.reminders.allowed = false;
      expect(await s.store.setReminders(true), isFalse);
      expect(s.store.remindersOn, isFalse);
    });

    test('reading right after writing or clearing gives the new value', () async {
      final folder = Directory.systemTemp.createTempSync('kept');
      final store = FileStore(folder)..write('settings/theme', 'light');
      await store.written;
      store.write('settings/theme', 'dark');
      expect(store.read('settings/theme'), 'dark');
      store
        ..write('u1/note', 'a')
        ..clear('u1/');
      expect(store.read('u1/note'), isNull);
      store.clear('settings/');
      expect(store.read('settings/theme'), isNull);
      store.write('settings/theme', 'system');
      expect(store.read('settings/theme'), 'system');
      await store.written;
      for (final kept in [store, FileStore(folder)]) {
        expect((kept.read('settings/theme'), kept.read('u1/note')), ('system', null));
      }
      folder.deleteSync(recursive: true);
    });

    test('files on the phone survive a restart and can be cleared', () async {
      final folder = Directory.systemTemp.createTempSync('kept');
      final store = FileStore(folder)
        ..write('u1/saved', [1])
        ..write('guest/saved', [2])
        ..write('u1/saved', [3]);
      await store.written;
      expect(FileStore(folder).read('u1/saved'), [3]);
      store.clear('u1/');
      await store.written;
      expect(FileStore(folder).read('u1/saved'), isNull);
      expect(FileStore(folder).read('guest/saved'), [2]);
      folder.deleteSync(recursive: true);
    });
  });
}
