import 'package:flutter_test/flutter_test.dart';
import 'package:openly/backend.dart';
import 'package:openly/dates.dart';
import 'package:openly/filters.dart';
import 'package:openly/model.dart';
import 'package:openly/reminders.dart';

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

  group('store', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('shows the kept list when there is no internet', () async {
      final first = await setUpStore(kept: {});
      expect(first.store.opportunities, hasLength(5));
      final second = await setUpStore(backend: FakeBackend()..offline = true);
      expect(second.store.opportunities, hasLength(5));
      expect(second.store.loadedAt, today);
      expect(second.store.loadError, offlineMessage);
    });

    test('without an account the list stays on the phone and plans reminders', () async {
      final s = await setUpStore(kept: {});
      await s.store.save('d');
      await s.store.setNote('d', 'CV lazımdır');
      await pumpEventQueue();
      expect(s.backend.calls, ['list']);
      expect(s.reminders.planned, hasLength(3));

      final again = await setUpStore();
      expect(again.store.saved['d']!.note, 'CV lazımdır');

      await again.store.setStatus('d', 'applied');
      await pumpEventQueue();
      expect(again.reminders.planned, isEmpty);
    });

    test('signing in moves the phone list to the account, signing out leaves nothing', () async {
      final s = await setUpStore(kept: {});
      s.backend.server = {'c': const SavedEntry(status: 'accepted')};
      await s.store.save('a');
      await s.store.setStatus('a', 'applied');
      await s.backend.signIn('aysel@example.com', 'dogru-sifre');
      await pumpEventQueue();
      expect(s.store.saved.keys, unorderedEquals(['a', 'c']));
      expect(s.backend.server['a']!.status, 'applied');

      await s.backend.signOut();
      await pumpEventQueue();
      expect(s.store.saved, isEmpty);
      final again = await setUpStore();
      expect(again.store.saved, isEmpty);
    });

    test('a refused change is taken back', () async {
      final s = await setUpStore(kept: {});
      s.backend.switchUser('u1');
      await pumpEventQueue();
      s.backend.offline = true;
      await expectLater(s.store.save('a'), throwsA(isA<AppError>()));
      expect(s.store.saved, isEmpty);
    });

    test('reminders can be switched off, and stay off when the phone refuses', () async {
      final s = await setUpStore(kept: {});
      await s.store.save('d');
      expect(await s.store.setReminders(false), isTrue);
      await pumpEventQueue();
      expect(s.reminders.planned, isEmpty);
      s.reminders.allowed = false;
      expect(await s.store.setReminders(true), isFalse);
      expect(s.store.remindersOn, isFalse);
    });
  });
}
