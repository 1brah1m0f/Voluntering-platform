import 'package:material_ui/material_ui.dart';

import '../data/filters.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'common.dart';
import 'learn_pages.dart';
import 'notes_page.dart';
import 'opportunity_card.dart';
import 'profile_page.dart';
import 'shell.dart';

/// What is due on the person's list, then what to look at next.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final profile = store.profile;
    final open = sortByDeadline(store.opportunities.where(store.isOpen), store.now);
    final due = open.where((o) => store.saved[o.id]?.status == 'saved').take(3).toList();
    final interests = profile?.interests ?? const <String>[];
    final fits = interests.isEmpty ? 0 : open.where((o) => o.interests.any(interests.contains)).length;
    final picks = _picks(store, open).take(5).toList();
    final name = profile?.firstName ?? '';

    return Scaffold(
      appBar: AppBar(title: Image.asset('assets/brand/logo-white.png', height: 28, semanticLabel: 'Openly')),
      body: PageList(
        onRefresh: store.refresh,
        children: [
          Text(name.isEmpty ? 'Salam' : 'Salam, $name', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            store.opportunities.isEmpty
                ? (store.loadError ?? 'Fürsətlər yüklənir…')
                : '${open.length} açıq fürsət var${fits == 0 ? '.' : ', $fits fürsət maraqlarına uyğundur.'}',
            style: context.text.bodyMedium!.copyWith(color: context.look.muted),
          ),
          if (store.waiting > 0) ...[const SizedBox(height: 14), const WaitingNote()],
          Heading('Son tarixi yaxınlaşanlar', link: due.isEmpty ? null : 'Siyahıma bax', onLink: () => Shell.open(context, Shell.saved), top: 22),
          if (due.isEmpty)
            const Notice('Bəyəndiyin fürsəti saxla, burada son tarixini görərsən və vaxtında xatırladarıq.', icon: Icons.bookmark_add_outlined)
          else
            ..._cards(due, footer: (o) => _Prep(o, store.saved[o.id]!)),
          if (!store.signedIn) ...[
            const SizedBox(height: 16),
            Notice(
              'Pulsuz hesabla maraqlarına uyğun fürsətləri, siyahını və qeydlərini hər cihazda görərsən.',
              icon: Icons.person_add_alt_1_rounded,
              button: 'Daxil ol və ya hesab yarat',
              onPressed: () => openAuth(context),
            ),
          ] else if (profile != null && interests.isEmpty) ...[
            const SizedBox(height: 16),
            Notice(
              'Maraqlarını seçsən, sənə uyğun fürsətləri ayırarıq.',
              icon: Icons.interests_rounded,
              button: 'Maraqları seç',
              onPressed: () => openPage<void>(context, const ProfilePage()),
            ),
          ],
          if (store.searches.isNotEmpty) ...[const Heading('Axtarışların'), const _Searches()],
          if (picks.isNotEmpty) ...[
            Heading(
              interests.isEmpty ? 'Tezliklə bağlanır' : 'Sənə uyğun fürsətlər',
              link: 'Hamısına bax',
              onLink: () => Shell.open(context, Shell.list, filters: Filters(mine: interests.isNotEmpty)),
            ),
            ..._cards(picks, fit: interests.isNotEmpty),
          ],
          Heading('Qeydlərim', link: 'Aç', onLink: () => openPage<void>(context, const NotesPage())),
          NoteTile(store.notes.firstOrNull),
          const Heading('Oxumağa dəyər'),
          const GuideLinks(),
        ],
      ),
    );
  }

  /// What the profile says the person wants and hasn't saved, best match or soonest first.
  static Iterable<Opportunity> _picks(Store store, List<Opportunity> open) {
    final p = store.profile;
    final fresh = open.where((o) => !store.saved.containsKey(o.id)).toList();
    if (p == null) return fresh;
    final wanted = [
      for (final o in fresh)
        if ((p.interests.isEmpty || o.interests.any(p.interests.contains)) &&
            (p.wantedKinds.isEmpty || p.wantedKinds.contains(o.kind)) &&
            (!p.fundedOnly || o.fullyFunded) &&
            const {null, AgeFit.ok}.contains(ageFit(o, p.birthYear)))
          o,
    ];
    return p.interests.isEmpty ? wanted : sortByMatch(wanted, store.matches);
  }

  static Iterable<Widget> _cards(List<Opportunity> list, {bool fit = false, Widget Function(Opportunity)? footer}) => [
    for (final (i, o) in list.indexed)
      Padding(
        key: ValueKey(o.id),
        padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
        child: OpportunityCard(o, showDeadline: true, showFit: fit, footer: footer?.call(o)),
      ),
  ];
}

class _Prep extends StatelessWidget {
  const _Prep(this.item, this.entry);
  final Opportunity item;
  final SavedEntry entry;

  @override
  Widget build(BuildContext context) {
    final steps = checklistFor(item, accepted: false);
    final done = steps.keys.where(entry.checklist.contains).length;
    return Padding(
      padding: const EdgeInsets.only(top: 12, right: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hazırlıq: ${steps.length} addımdan $done hazırdır', style: context.text.bodySmall),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: done / steps.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              backgroundColor: context.look.line,
            ),
          ),
        ],
      ),
    );
  }
}

/// Saved searches with how many match, and how many of those are new since the last look.
class _Searches extends StatelessWidget {
  const _Searches();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, s) in store.searches.indexed) ...[
            if (i > 0) const Divider(indent: 16),
            Builder(
              builder: (context) {
                final filters = Filters.fromParams(s.params);
                final found = filters.apply(store.opportunities, store.now, interests: store.profile?.interests ?? const []);
                final fresh = found.where((o) => o.createdAt.isAfter(s.seenAt)).length;
                return ListTile(
                  contentPadding: const EdgeInsets.only(left: 16, right: 4),
                  title: Text(s.name, style: context.text.titleSmall),
                  subtitle: Text(
                    '${found.length} fürsət${fresh > 0 ? ', $fresh yeni' : ''}',
                    style: context.text.bodySmall!.copyWith(color: fresh > 0 ? context.look.good : null),
                  ),
                  trailing: IconButton(
                    tooltip: 'Axtarışı sil',
                    icon: Icon(Icons.close_rounded, color: context.look.muted),
                    onPressed: () => attempt(context, () => store.change(Change.delete(Section.searches, s.id))),
                  ),
                  onTap: () {
                    attempt(context, () => store.change(Change.update(Section.searches, s.id, {'last_seen_at': store.now.toUtc().toIso8601String()})));
                    Shell.open(context, Shell.list, filters: filters);
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
