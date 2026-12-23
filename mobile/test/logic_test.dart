import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openly/data/backend.dart';
import 'package:openly/data/dates.dart';
import 'package:openly/data/filters.dart';
import 'package:openly/data/local.dart';
import 'package:openly/data/model.dart';
import 'package:openly/data/person.dart';
import 'package:openly/data/reminders.dart';
import 'package:openly/data/section.dart';
import 'package:openly/data/student.dart';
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

  group('studying abroad', () {
    test('when something closes', () {
      final exact = ClosingTime.of(deadline: DateTime(2027, 1, 10), now: today);
      expect((exact.days, exact.open), (18, true));
      // The window goes over the new year.
      final window = ClosingTime.of(opens: 11, closes: 1, now: today);
      expect((window.open, window.days, window.label), (true, 39, 'Açıqdır, adətən bağlanır: yanvar'));
      final later = ClosingTime.of(opens: 3, closes: 5, now: today);
      expect((later.open, later.label), (false, 'Açılır: mart'));
      expect(ClosingTime.of(now: today).order, double.infinity);
    });
    test('fits the plan', () {
      final tum = University(sampleUniversities.first);
      expect(tum.yearlyCost, (min: 16000, max: 18000));
      expect(universityMisses(tum, const StudentPrefs({'level': 'phd', 'budget': 10000, 'ielts': 6})), [
        'Səviyyən üçün deyil',
        'Büdcədən bahadır',
        'IELTS 6.5 lazımdır',
      ]);
      expect(universityMisses(tum, const StudentPrefs({'level': 'master', 'field': 'cs', 'budget': 16000, 'ielts': 6.5})), isEmpty);
      expect(euros(1234567), '1 234 567 €');
    });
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

    test('a student account also gets the catalogue', () async {
      final s = await setUpStore(backend: studentBackend());
      expect(s.store.scholarships, hasLength(2));
      expect(s.store.student, isTrue);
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
