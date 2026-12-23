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
import 'package:openly/data/filters.dart';
import 'package:openly/data/local.dart';
import 'package:openly/data/model.dart';
import 'package:openly/data/person.dart';
import 'package:openly/data/reminders.dart';
import 'package:openly/data/section.dart';
import 'package:openly/data/world.dart';
import 'package:openly/ui/ai_pages.dart';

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
    ({ChatLine line, Wish wish}) ask(String q, {Wish before = const Wish(), Opportunity? about}) =>
        answerFromList(q, open: open, now: today, before: before, about: about);

    test('finds by country, kind, topic, month, age, costs and place, with Azerbaijani endings', () {
      for (final (q, found) in [
        ('İtaliyada nə var?', ['a']),
        ('gurcustana getmek isteyirem', ['b']),
        ('Könüllülük proqramları', ['d']),
        ('ekologiyaya aid mübadilə', ['b']),
        ('fevralda hansı təlimlər var', ['a']),
        ('Xərcləri tam qarşılananlar', ['b', 'a']),
        ('onlayn proqramlar', ['c']),
        ('Bu həftə nə bağlanır?', ['b', 'a', 'c']),
        ('BMT', ['c']),
        ('tərcümə', ['c']),
        ('Hansı fürsətlər var?', ['b', 'a', 'c', 'd']),
      ]) {
        expect(ask(q).line.ids, found, reason: q);
      }
      // Training usually starts at 18, exchanges at 13.
      expect(ask('16 yaşım var, mübadilə').line.ids, ['b']);
      expect(ask('16 yaşım var').line.ids, isNot(contains('a')));
    });

    test('goes on from the last question', () {
      final first = ask('Təlim kursları');
      expect(first.line.ids, ['a']);
      expect(ask('Bəs mübadilə?', before: first.wish).line.ids, ['b']);
      expect(ask('Bəs onlayn?', before: ask('BMT').wish).line.ids, ['c']);
    });

    test('says when there is nothing, and shows the nearest', () {
      final none = ask('İtaliyada könüllülük');
      expect(none.line.text, contains('Hazırda tam belə fürsət yoxdur'));
      expect(none.line.ids, ['a']);
      expect(ask('Yaponiyada nə var?').line.text, contains('Hazırda belə açıq fürsət yoxdur (yaponiya)'));
      expect(ask('Hava necə olacaq?').line.text, isNot(contains('tapdıqlarım')));
    });

    test('knows how things work, and the facts of one opening', () {
      expect(ask('Motivasiya məktubunu necə yazım?').line.text, contains('4 hissə'));
      final a = all.firstWhere((o) => o.id == 'a');
      expect(ask('Son tarix nə vaxtdır?', about: a).line.text, contains('26 dekabr 2026'));
      expect(ask('Xərcləri kim qarşılayır?', about: a).line.text, contains('tam qarşılanır'));
      expect(ask('Yaş həddi var?', about: a).line.text, contains('18 və yuxarı'));
    });

    test('suggests only what has an answer', () {
      expect(suggestions(open, today), containsAll(['Bu həftə nə bağlanır?', 'Onlayn proqramlar']));
      expect(suggestions(const [], today), ['Motivasiya məktubunu necə yazım?']);
      for (final q in suggestions(open, today)) {
        expect(ask(q).line.text, isNot(contains('tapmadım')), reason: q);
      }
    });

    test('a message survives being kept on the phone', () {
      const line = ChatLine('Salam', ids: ['a'], next: ['Bəs?'], source: 'x');
      final back = ChatLine.fromJson(jsonDecode(jsonEncode(line)))!;
      expect((back.text, back.mine, back.ids.single, back.next.single, back.source), ('Salam', false, 'a', 'Bəs?', 'x'));
      expect(ChatLine.fromJson('broken'), isNull);
    });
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
