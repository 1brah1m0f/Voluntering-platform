import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/filters.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'calendar_page.dart';
import 'common.dart';
import 'detail_page.dart';
import 'learn_pages.dart';
import 'map_page.dart';
import 'notes_page.dart';
import 'opportunity_card.dart';
import 'profile_page.dart';
import 'quiz_page.dart';
import 'shell.dart';

/// What the person has to do next, and ways into everything else.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final open = sortByDeadline(store.opportunities.where(store.isOpen), store.now);
    final dated = open.where((o) => !o.alwaysOpen).toList();
    final due = open.where((o) => store.saved[o.id]?.status == 'saved').toList();
    final margin = sideMargin(context);

    return RefreshIndicator(
      onRefresh: store.refresh,
      edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: margin,
            title: Image.asset('assets/brand/logo-white.png', height: 28, semanticLabel: 'Openly'),
            actions: [
              IconButton(
                tooltip: store.signedIn ? 'Profil' : 'Daxil ol',
                onPressed: () => store.signedIn ? openPage<void>(context, const ProfilePage()) : openAuth(context),
                icon: store.signedIn
                    ? Avatar(url: store.profile?.avatarUrl ?? '', name: store.profile?.fullName ?? '', size: 32)
                    : const Icon(Icons.account_circle_outlined, size: 28),
              ),
              SizedBox(width: margin - 8),
            ],
          ),
          SliverToBoxAdapter(
            child: _Hello(open: open.length, margin: margin),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(margin, 4, margin, 32),
            sliver: SliverList.list(
              children: [
                if (store.waiting > 0) ...[const SizedBox(height: 14), const WaitingNote()],
                if (store.opportunities.isEmpty && store.loadError != null) ...[
                  const SizedBox(height: 16),
                  Notice(
                    'Fürsətlər hələ yüklənməyib. Bağlantı yarananda özü yüklənəcək.',
                    icon: Icons.wifi_off_rounded,
                    button: 'İndi yoxla',
                    onPressed: store.loading ? null : store.refresh,
                  ),
                ],
                if (due.isNotEmpty) ...[
                  Heading('Növbəti addımın', link: due.length == 1 ? null : 'Siyahıda ${due.length}', onLink: () => Shell.open(context, Shell.saved), top: 24),
                  _NextStep(due.first, store.saved[due.first.id]!, key: ValueKey(due.first.id)),
                ],
                if (dated.isNotEmpty) ...[
                  Heading('Nə vaxt bağlanır?', link: 'Təqvim', onLink: () => openPage<void>(context, const CalendarPage()), top: due.isEmpty ? 24 : 32),
                  _Days(dated),
                ],
                if (store.searches.isNotEmpty) ...[const Heading('Axtarışların'), const _Searches()],
                const SizedBox(height: 32),
                const MapCard(),
                if (store.volunteer.isEmpty) ...[const SizedBox(height: 12), const QuizCard()],
                if (!store.signedIn) ...[
                  const SizedBox(height: 12),
                  Notice(
                    'Pulsuz hesabla siyahını və qeydlərini hər cihazda görərsən.',
                    icon: Icons.person_add_alt_1_rounded,
                    button: 'Daxil ol və ya hesab yarat',
                    onPressed: () => openAuth(context),
                  ),
                ],
                Heading('Qeydlərim', link: 'Hamısı', onLink: () => openPage<void>(context, const NotesPage())),
                const NoteStrip(),
                Heading('Oxumağa dəyər', link: 'Hamısı', onLink: () => openPage<void>(context, const LearnPage())),
                const GuideStrip(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The greeting and the search box, on the blue of the bar above.
class _Hello extends StatelessWidget {
  const _Hello({required this.open, required this.margin});
  final int open;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final name = store.profile?.firstName ?? '';
    return ColoredBox(
      color: context.look.band,
      child: Padding(
        padding: EdgeInsets.fromLTRB(margin, 8, margin, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name.isEmpty ? 'Salam' : 'Salam, $name', style: context.text.headlineSmall!.copyWith(color: Colors.white)),
            const SizedBox(height: 4),
            Text(
              store.opportunities.isEmpty ? (store.loadError ?? 'Fürsətlər yüklənir…') : '$open açıq fürsət var',
              style: context.text.bodyLarge!.copyWith(color: const Color(0xFFDCE8FB)),
            ),
            const SizedBox(height: 16),
            Semantics(
              button: true,
              label: 'Fürsətlərdə axtar',
              excludeSemantics: true,
              child: Material(
                color: context.look.card,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    store.startSearch = true;
                    Shell.open(context, Shell.list);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: context.look.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Ölkə, mövzu və ya proqram', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The nearest deadline on the person's list, and the next thing to do for it, which can be ticked here.
class _NextStep extends StatelessWidget {
  const _NextStep(this.item, this.entry, {super.key});
  final Opportunity item;
  final SavedEntry entry;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final steps = checklistFor(item, accepted: false);
    final done = steps.keys.where(entry.checklist.contains).length;
    final next = steps.entries.where((s) => !entry.checklist.contains(s.key)).firstOrNull;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      onTap: () => openPage<void>(context, DetailPage(id: item.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DeadlineTag(item.deadline, daysUntil(item.deadline, store.now)),
          const SizedBox(height: 10),
          Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
          const SizedBox(height: 14),
          Semantics(
            label: '${steps.length} addımdan $done hazırdır',
            excludeSemantics: true,
            child: Row(
              children: [
                // One part for each step.
                for (var i = 0; i < steps.length; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: 6,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(color: i < done ? context.look.good : context.look.line, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                const SizedBox(width: 8),
                Text('$done/${steps.length}', style: context.text.labelMedium),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (next == null)
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: context.look.good),
                const SizedBox(width: 12),
                Expanded(child: Text('Hazırsan', style: context.text.bodyMedium)),
                Flexible(
                  child: TextButton(
                    onPressed: () => openPage<void>(context, DetailPage(id: item.id)),
                    child: const Text('Müraciət et'),
                  ),
                ),
              ],
            )
          else
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: false,
              title: Text(next.value, style: context.text.bodyMedium),
              onChanged: (_) {
                HapticFeedback.lightImpact();
                attempt(
                  context,
                  () => store.change(
                    Change.update(Section.saved, item.id, {
                      'checklist': [...entry.checklist, next.key],
                    }),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// The next weeks as days to touch; under them what closes on the chosen one.
class _Days extends StatefulWidget {
  const _Days(this.open);

  /// By deadline.
  final List<Opportunity> open;

  @override
  State<_Days> createState() => _DaysState();
}

class _DaysState extends State<_Days> {
  static const _short = ['B.e', 'Ç.a', 'Ç', 'C.a', 'C', 'Ş', 'B'];
  final _chosenKey = GlobalKey();
  DateTime? _chosen;
  DateTime? _shown;

  /// Brings the chosen day into the row, without moving the page itself.
  void _reveal(DateTime day) {
    if (day == _shown) return;
    final first = _shown == null;
    _shown = day;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final button = _chosenKey.currentContext;
      if (button == null || !button.mounted) return;
      Scrollable.of(button).position.ensureVisible(
        button.findRenderObject()!,
        alignment: 0.5,
        duration: first || MediaQuery.disableAnimationsOf(button) ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = StoreScope.of(context).now;
    final counts = <DateTime, int>{};
    for (final o in widget.open) {
      counts[o.deadline] = (counts[o.deadline] ?? 0) + 1;
    }
    final first = widget.open.first.deadline;
    // Three weeks, or up to the first deadline when nothing closes before that.
    final length = daysUntil(first, now) >= 21 ? daysUntil(first, now) + 3 : 21;
    final days = [for (var i = 0; i < length; i++) DateTime(now.year, now.month, now.day + i)];
    final chosen = _chosen != null && days.contains(_chosen) ? _chosen! : first;
    _reveal(chosen);
    final closing = widget.open.where((o) => o.deadline == chosen).toList();
    final after = widget.open.where((o) => o.deadline.isAfter(chosen)).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Strip(
          gap: 6,
          children: [
            for (final day in days)
              _DayButton(
                key: day == chosen ? _chosenKey : null,
                day: day,
                name: _short[day.weekday - 1],
                count: counts[day] ?? 0,
                chosen: day == chosen,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _chosen = day);
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            key: ValueKey(chosen),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (closing.isEmpty)
                Panel(
                  onTap: after == null || !days.contains(after.deadline) ? null : () => setState(() => _chosen = after.deadline),
                  child: Text(
                    '${chosen.day} ${monthName(chosen)}: heç nə bağlanmır.${after == null ? '' : ' Növbəti: ${after.deadline.day} ${monthName(after.deadline)}.'}',
                    style: context.text.bodyMedium,
                  ),
                ),
              if (closing.isNotEmpty) OpeningGroup(closing.take(2).toList(), showDeadline: false),
              if (closing.length > 2)
                TextButton(
                  onPressed: () => Shell.open(context, Shell.list, filters: const Filters()),
                  child: Text('Daha ${closing.length - 2} fürsət'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({super.key, required this.day, required this.name, required this.count, required this.chosen, required this.onTap});
  final DateTime day;
  final String name;
  final int count;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = chosen ? context.colors.onPrimary : (count > 0 ? context.colors.onSurface : context.look.muted);
    return Semantics(
      button: true,
      selected: chosen,
      label: '${formatDate(day)}, ${count == 0 ? 'heç nə bağlanmır' : '$count fürsət bağlanır'}',
      excludeSemantics: true,
      child: Material(
        color: chosen ? context.colors.primary : (count > 0 ? context.look.card : Colors.transparent),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: count > 0 && !chosen ? BorderSide(color: context.look.line) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 9, 4, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name, style: context.text.labelSmall!.copyWith(color: ink)),
                    const SizedBox(height: 2),
                    Text('${day.day}', style: context.text.titleMedium!.copyWith(color: ink)),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // One dot for each opening, up to three.
                        for (var i = 0; i < count.clamp(1, 3); i++)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            decoration: BoxDecoration(
                              color: count == 0 ? Colors.transparent : (chosen ? context.colors.onPrimary : context.colors.primary),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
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
