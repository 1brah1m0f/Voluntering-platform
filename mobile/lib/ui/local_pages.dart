import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/dates.dart';
import '../data/details.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'detail_page.dart';
import 'listing_text.dart';
import 'opportunity_card.dart';
import 'story.dart';

/// The opening that a programme has now, if it has one.
Opportunity? openingOf(LocalProgram p, Store store) =>
    p.accepts(store.now) ? store.opportunities.where((o) => o.program == p.name && store.isOpen(o)).firstOrNull : null;

/// Said of the programmes that may take nobody now.
const _ask = 'Qəbulu əvvəlcə dəqiqləşdir';

/// Every volunteering programme in Azerbaijan, those that take people now first.
class LocalProgramsPage extends StatefulWidget {
  const LocalProgramsPage({super.key});

  @override
  State<LocalProgramsPage> createState() => _LocalProgramsPageState();
}

class _LocalProgramsPageState extends State<LocalProgramsPage> {
  /// Null for all of them.
  String? _only;

  static final Map<String, bool Function(LocalProgram)> _choices = {
    // Only those that say so: no age limit in the text is no promise.
    '18 yaşdan kiçiklər': (p) => p.ages != null && p.ages!.$1 > 0 && p.ages!.$1 < 18,
    'Bakıdan kənarda da': (p) => !p.online && p.city != 'Bakı',
  };

  @override
  Widget build(BuildContext context) {
    final now = StoreScope.of(context).now;
    final all = Content.all.localPrograms;
    final list = _only == null ? all : all.where(_choices[_only]!).toList();
    final far = DateTime(2099);
    final open = list.where((p) => p.accepts(now)).toList()..sort((a, b) => (a.deadline ?? far).compareTo(b.deadline ?? far));
    final unsure = list.where((p) => p.status == 'check').toList();
    final later = list.where((p) => p.status != 'check' && !p.accepts(now)).toList();
    Widget chip(String label, String? value, int count) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text('$label  $count'),
        selected: _only == value,
        onSelected: (_) {
          HapticFeedback.selectionClick();
          setState(() => _only = _only == value ? null : value);
        },
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Yerli proqramlar')),
      body: PageList(
        children: [
          Text('Azərbaycanda könüllülük proqramları', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text('Şərtləri ${formatDate(Content.all.localChecked)} tarixində rəsmi səhifələrdən və elanlardan yoxlamışıq.', style: context.text.bodySmall),
          const SizedBox(height: 10),
          Wrap(
            children: [
              chip('Hamısı', null, all.length),
              for (final MapEntry(key: name, value: fits) in _choices.entries) chip(name, name, all.where(fits).length),
            ],
          ),
          if (open.isNotEmpty) ...[Heading('Hazırda qəbul edir (${open.length})', top: 18), _Programs(open)],
          if (unsure.isNotEmpty) ...[
            const Heading(_ask),
            Text('Müraciət yolu var, amma indi könüllü götürdüklərini təsdiqləyə bilmədik.', style: context.text.bodySmall),
            const SizedBox(height: 12),
            _Programs(unsure),
          ],
          if (later.isNotEmpty) ...[
            const Heading('Növbəti qəbulu gözləyir'),
            Text('Şərtlərinə indidən bax, qəbul açılanda hazır ol.', style: context.text.bodySmall),
            const SizedBox(height: 12),
            _Programs(later),
          ],
        ],
      ),
    );
  }
}

class _Programs extends StatelessWidget {
  const _Programs(this.list);
  final List<LocalProgram> list;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, p) in list.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          _ProgramRow(p, key: ValueKey(p.id)),
        ],
      ],
    ),
  );
}

class _ProgramRow extends StatelessWidget {
  const _ProgramRow(this.p, {super.key});
  final LocalProgram p;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final accepts = p.accepts(store.now);
    final opening = openingOf(p, store);
    return InkWell(
      onTap: () => openPage<void>(context, opening == null ? LocalProgramPage(p) : DetailPage(id: opening.id)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (programLogo(p.name) != null) ...[ProgramMark(p.name, height: 30), const SizedBox(height: 8)],
            Text(p.name, style: context.text.titleMedium),
            const SizedBox(height: 2),
            Text(p.tagline, style: context.text.bodySmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (accepts) _Until(p),
                if (p.ages case final ages?) IconLine(Icons.cake_outlined, ageText(ages)),
                IconLine(p.online ? Icons.wifi_rounded : Icons.place_outlined, p.place),
              ],
            ),
            if (!accepts && p.season.isNotEmpty) ...[const SizedBox(height: 8), Text(p.season, style: context.text.bodySmall)],
          ],
        ),
      ),
    );
  }
}

/// Until when it takes applications, or that it always does.
class _Until extends StatelessWidget {
  const _Until(this.p);
  final LocalProgram p;

  @override
  Widget build(BuildContext context) => switch (p.deadline) {
    final day? => DeadlineTag(day, daysUntil(day, StoreScope.of(context).now)),
    null => Tag('Daimi qəbul', icon: Icons.event_available_rounded, color: context.look.good),
  };
}

/// What a programme asks for, also while it takes nobody.
class LocalProgramPage extends StatelessWidget {
  const LocalProgramPage(this.p, {super.key});
  final LocalProgram p;

  @override
  Widget build(BuildContext context) {
    final accepts = p.accepts(StoreScope.of(context).now);
    final facts = [
      ('Təşkilatçı', p.organizer),
      if (p.ages case final ages?) ('Yaş', ageText(ages)),
      ('Yer', p.regions.isEmpty ? p.place : p.regions),
      if (p.interests.isNotEmpty) ('Mövzular', p.interests.map((id) => topics[id] ?? id).join(', ')),
    ];
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(tooltip: 'Paylaş', icon: const Icon(Icons.share_rounded), onPressed: () => shareProgram(context, p)),
          const SizedBox(width: 4),
        ],
      ),
      body: PageList(
        children: [
          if (programLogo(p.name) != null) ...[
            Align(alignment: Alignment.centerLeft, child: ProgramMark(p.name, height: 40)),
            const SizedBox(height: 14),
          ],
          Text(p.name, style: context.text.headlineSmall),
          Text(p.tagline, style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: accepts
                ? _Until(p)
                : p.status == 'check'
                ? const Tag(_ask, icon: Icons.help_outline_rounded)
                : const Tag('Qəbul hazırda bağlıdır', icon: Icons.event_busy_rounded),
          ),
          if (!accepts && p.season.isNotEmpty) ...[const SizedBox(height: 8), Text(p.season, style: context.text.bodySmall)],
          const SizedBox(height: 16),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                for (final (i, (label, value)) in facts.indexed) ...[
                  if (i > 0) const Divider(),
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 104, child: Text(label, style: context.text.bodySmall)),
                          Expanded(child: Text(value, style: context.text.titleSmall)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          ListingText(p.details),
          const SizedBox(height: 20),
          Text('Məlumat ${formatDate(Content.all.localChecked)} tarixində yoxlanılıb. Müraciətdən əvvəl şərtlərə rəsmi səhifədə bir də bax.', style: context.text.bodySmall),
          const SizedBox(height: 12),
          LinkPanel([
            LinkRow(
              icon: Icons.public_rounded,
              title: LocalProgram.isPortal(p.infoUrl) ? 'Proqram haqqında elan' : 'Proqram haqqında rəsmi səhifə',
              outside: true,
              onTap: () => openLink(context, p.infoUrl),
            ),
          ]),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => openLink(context, p.url),
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
            label: Text(LocalProgram.isPortal(p.url) ? 'Elana bax' : (accepts ? 'Rəsmi səhifədə müraciət et' : 'Rəsmi səhifəsinə bax')),
          ),
        ],
      ),
    );
  }
}
