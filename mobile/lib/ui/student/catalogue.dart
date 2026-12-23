import 'package:material_ui/material_ui.dart';

import '../../data/content.dart';
import '../../data/filters.dart';
import '../../data/section.dart';
import '../../data/store.dart';
import '../../data/student.dart';
import '../../theme.dart';
import '../ai_pages.dart';
import '../common.dart';

const _disclaimer = 'Məbləğlər və tarixlər təxminidir və hər il dəyişir. Müraciətdən əvvəl rəsmi səhifədə yoxla.';

ClosingTime closingOf(Scholarship s, DateTime now) => ClosingTime.of(deadline: s.deadline, opens: s.opensMonth, closes: s.closesMonth, now: now);

class ClosingLine extends StatelessWidget {
  const ClosingLine(this.closes, {super.key});
  final ClosingTime closes;

  @override
  Widget build(BuildContext context) => IconLine(
    Icons.schedule_rounded,
    closes.label,
    color: switch (closes) {
      ClosingTime(date: != null, days: final d?) when d <= 14 => context.look.urgent,
      ClosingTime(open: true, days: final d?) when d <= 45 => context.look.soon,
      ClosingTime(open: true) => context.look.good,
      _ => null,
    },
  );
}

/// Whether it fits "Mənim planım", or why not. Nothing while the plan is empty.
class _Fit extends StatelessWidget {
  const _Fit(this.misses);
  final List<String> misses;

  @override
  Widget build(BuildContext context) {
    if (!StoreScope.of(context).profile!.studentPrefs.any) return const SizedBox.shrink();
    return misses.isEmpty
        ? IconLine(Icons.check_circle_rounded, 'Sənə uyğundur', color: context.look.good)
        : IconLine(Icons.info_outline_rounded, misses.join(', '), color: context.look.soon);
  }
}

class _Choice {
  String query = '';
  String? level;
  String? field;
  String? country;
  bool open = false;
  bool fits = false;
  bool byName = false;

  bool matches(List<String> names, List<String> levels, List<String> fields, String where) =>
      plain(names.join(' ')).contains(plain(query.trim())) &&
      (level == null || levels.contains(level)) &&
      (field == null || fields.contains(field)) &&
      (country == null || where == country);
}

/// Search, filters and order, shared by the two lists.
class _Bar extends StatelessWidget {
  const _Bar({required this.choice, required this.countries, required this.onChanged, required this.count, this.withOpen = false, required this.order});
  final _Choice choice;
  final List<String> countries;
  final ValueChanged<VoidCallback> onChanged;
  final int count;
  final bool withOpen;

  /// Name of the usual order.
  final String order;

  @override
  Widget build(BuildContext context) {
    final c = choice;
    Widget pick(String label, Map<String, String> options, String? value, ValueChanged<String?> set) => PopupMenuButton<(String?,)>(
      tooltip: label,
      onSelected: (v) => onChanged(() => set(v.$1)),
      itemBuilder: (_) => [
        PopupMenuItem(value: const (null,), child: Text('$label: hamısı')),
        for (final MapEntry(key: id, value: name) in options.entries) PopupMenuItem(value: (id,), child: Text(name)),
      ],
      child: IgnorePointer(
        child: InputChip(
          label: Text(value == null ? label : options[value] ?? value),
          selected: value != null,
          onPressed: () {},
          avatar: const Icon(Icons.expand_more_rounded, size: 18),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (q) => onChanged(() => c.query = q),
          decoration: const InputDecoration(hintText: 'Ad və ya ölkə üzrə axtar', prefixIcon: Icon(Icons.search_rounded)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            pick('Səviyyə', Content.all.levels, c.level, (v) => c.level = v),
            pick('İxtisas', Content.all.fields, c.field, (v) => c.field = v),
            pick('Ölkə', {for (final x in countries) x: x}, c.country, (v) => c.country = v),
            if (StoreScope.of(context).profile!.studentPrefs.any)
              FilterChip(label: const Text('Mənə uyğun'), selected: c.fits, onSelected: (on) => onChanged(() => c.fits = on)),
            if (withOpen) FilterChip(label: const Text('İndi açıqdır'), selected: c.open, onSelected: (on) => onChanged(() => c.open = on)),
          ],
        ),
        Row(
          children: [
            Expanded(child: Text('$count nəticə', style: context.text.bodySmall)),
            Flexible(
              child: TextButton(onPressed: () => onChanged(() => c.byName = !c.byName), child: Text(c.byName ? 'Sıra: ad' : 'Sıra: $order')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Said while the catalogue is not on the phone yet.
class _Empty extends StatelessWidget {
  const _Empty(this.loaded);
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (loaded) return const EmptyNote(icon: Icons.search_off_rounded, title: 'Bu filtrlərə uyğun nəticə yoxdur.');
    if (store.loading) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return EmptyNote(icon: Icons.cloud_off_rounded, title: 'Məlumat yüklənmədi', text: store.loadError, button: 'Yenidən cəhd et', onPressed: store.refresh);
  }
}

class ScholarshipList extends StatefulWidget {
  const ScholarshipList({super.key});

  @override
  State<ScholarshipList> createState() => _ScholarshipListState();
}

class _ScholarshipListState extends State<ScholarshipList> with AutomaticKeepAliveClientMixin {
  final _choice = _Choice();

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final store = StoreScope.of(context);
    final prefs = store.profile!.studentPrefs;
    final rows = [
      for (final s in store.scholarships)
        if (_choice.matches([s.name, s.provider, s.country], s.levels, s.fields.isEmpty ? Content.all.fields.keys.toList() : s.fields, s.country) &&
            (!_choice.open || (closingOf(s, store.now).open ?? false)) &&
            (!_choice.fits || scholarshipMisses(s, prefs).isEmpty))
          s,
    ];
    double order(Scholarship s) => closingOf(s, store.now).order;
    rows.sort((a, b) {
      if (_choice.byName) return plain(a.name).compareTo(plain(b.name));
      return order(a) != order(b) ? order(a).compareTo(order(b)) : a.sort - b.sort;
    });
    return PageList(
      onRefresh: store.refresh,
      children: [
        _Bar(
          choice: _choice,
          countries: {for (final s in store.scholarships) s.country}.toList()..sort((a, b) => plain(a).compareTo(plain(b))),
          onChanged: setState,
          count: rows.length,
          withOpen: true,
          order: 'son tarix',
        ),
        if (rows.isEmpty) _Empty(store.scholarships.isNotEmpty),
        for (final s in rows)
          Padding(
            key: ValueKey(s.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
              onTap: () => openPage<void>(context, ScholarshipPage(s)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.country, style: context.text.bodySmall),
                        Text(s.name, style: context.text.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            ClosingLine(closingOf(s, store.now)),
                            if (s.funding.isNotEmpty)
                              IconLine(
                                Icons.payments_rounded,
                                s.funding == 'full' ? 'Tam təqaüd' : 'Qismən təqaüd',
                                color: s.funding == 'full' ? context.look.good : null,
                              ),
                            IconLine(Icons.school_rounded, s.levels.map((l) => Content.all.levels[l] ?? l).join(', ')),
                            _Fit(scholarshipMisses(s, prefs)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _Mark(section: Section.savedScholarships, id: s.id),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(_disclaimer, style: context.text.bodySmall),
      ],
    );
  }
}

/// Bookmark for a scholarship or a university.
class _Mark extends StatelessWidget {
  const _Mark({required this.section, required this.id, this.color});
  final Section section;
  final String id;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final on = (section == Section.shortlist ? store.shortlist : store.savedScholarships).containsKey(id);
    return IconButton(
      tooltip: on ? 'Siyahıdan çıxar' : 'Siyahıma əlavə et',
      isSelected: on,
      icon: Icon(on ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: color ?? (on ? context.colors.primary : context.look.muted)),
      onPressed: () => attempt(context, () => store.change(on ? Change.delete(section, id) : Change.insert(section, id))),
    );
  }
}

class UniversityList extends StatefulWidget {
  const UniversityList({super.key});

  @override
  State<UniversityList> createState() => _UniversityListState();
}

class _UniversityListState extends State<UniversityList> with AutomaticKeepAliveClientMixin {
  final _choice = _Choice();
  final _compare = <String>[];

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final store = StoreScope.of(context);
    final prefs = store.profile!.studentPrefs;
    final rows = [
      for (final u in store.universities)
        if (_choice.matches([u.name, u.city, u.country], u.levels, u.fields, u.country) && (!_choice.fits || universityMisses(u, prefs).isEmpty)) u,
    ];
    int cost(University u) => u.yearlyCost?.min ?? 1 << 40;
    rows.sort((a, b) {
      if (_choice.byName) return plain(a.name).compareTo(plain(b.name));
      return cost(a) != cost(b) ? cost(a).compareTo(cost(b)) : a.sort - b.sort;
    });
    final chosen = [
      for (final u in store.universities)
        if (_compare.contains(u.id)) u,
    ];
    return Column(
      children: [
        Expanded(
          child: PageList(
            onRefresh: store.refresh,
            children: [
              _Bar(
                choice: _choice,
                countries: {for (final u in store.universities) u.country}.toList()..sort((a, b) => plain(a).compareTo(plain(b))),
                onChanged: setState,
                count: rows.length,
                order: 'ən ucuz',
              ),
              if (rows.isEmpty) _Empty(store.universities.isNotEmpty),
              for (final u in rows)
                Padding(
                  key: ValueKey(u.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    padding: const EdgeInsets.fromLTRB(16, 12, 6, 6),
                    onTap: () => openPage<void>(context, UniversityPage(u)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.place, style: context.text.bodySmall),
                              Text(u.name, style: context.text.titleMedium),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 14,
                                runSpacing: 6,
                                children: [
                                  IconLine(Icons.payments_rounded, 'İllik xərc: ${costText(u.yearlyCost)}'),
                                  if (u.minIelts != null) IconLine(Icons.translate_rounded, 'IELTS ${shortNumber(u.minIelts!)}+'),
                                  _Fit(universityMisses(u, prefs)),
                                ],
                              ),
                              TextButton.icon(
                                style: flatButton,
                                onPressed: () {
                                  if (!_compare.contains(u.id) && _compare.length == 3) {
                                    return showMessage(context, 'Ən çox 3 universitet müqayisə etmək olar.');
                                  }
                                  setState(() => _compare.contains(u.id) ? _compare.remove(u.id) : _compare.add(u.id));
                                },
                                icon: Icon(_compare.contains(u.id) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 20),
                                label: const Text('Müqayisə et'),
                              ),
                            ],
                          ),
                        ),
                        _Mark(section: Section.shortlist, id: u.id),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(_disclaimer, style: context.text.bodySmall),
            ],
          ),
        ),
        if (chosen.isNotEmpty)
          Material(
            color: context.look.card,
            shape: Border(top: BorderSide(color: context.look.line)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: sideMargin(context), vertical: 10),
              child: Row(
                children: [
                  TextButton(onPressed: () => setState(_compare.clear), child: const Text('Təmizlə')),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: chosen.length < 2 ? null : () => openPage<void>(context, ComparePage(chosen)),
                      child: Text(chosen.length < 2 ? 'Birini də seç' : 'Müqayisə et (${chosen.length})'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class ScholarshipPage extends StatelessWidget {
  const ScholarshipPage(this.s, {super.key});
  final Scholarship s;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final closes = closingOf(s, store.now);
    return Scaffold(
      appBar: AppBar(
        actions: [
          _Mark(section: Section.savedScholarships, id: s.id, color: Colors.white),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: _Official(s.url),
      body: PageList(
        children: [
          Text([s.provider, s.country].where((x) => x.isNotEmpty).join(', '), style: context.text.bodySmall),
          const SizedBox(height: 2),
          Text(s.name, style: context.text.headlineSmall),
          const SizedBox(height: 12),
          Wrap(spacing: 14, runSpacing: 6, children: [ClosingLine(closes), _Fit(scholarshipMisses(s, store.profile!.studentPrefs))]),
          const SizedBox(height: 14),
          _AiFit(kind: 'scholarship', id: s.id),
          const SizedBox(height: 14),
          _Table([
            ('Səviyyə', s.levels.map((l) => Content.all.levels[l] ?? l).join(', ')),
            ('İxtisas', s.fields.isEmpty ? 'İstənilən ixtisas' : s.fields.map((f) => Content.all.fields[f] ?? f).join(', ')),
            ('Qarşılanır', s.covers.map((c) => covers[c] ?? c).join(', ')),
          ]),
          _Text('Nəyi qarşılayır', s.coverage),
          _Text('Kim müraciət edə bilər', s.eligibility),
          _Text('Necə müraciət etməli', s.howToApply),
          _Text('Son tarix', s.deadlineNote),
          if (closes.date != null) ...[
            const SizedBox(height: 12),
            LinkPanel([
              LinkRow(
                icon: Icons.edit_calendar_rounded,
                title: 'Son tarixi təqvimə əlavə et',
                outside: true,
                onTap: () => openLink(context, _calendar(s, closes.date!)),
              ),
            ]),
          ],
          const SizedBox(height: 18),
          Text(_disclaimer, style: context.text.bodySmall),
        ],
      ),
    );
  }

  static String _calendar(Scholarship s, DateTime day) {
    String text(DateTime d) => '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';
    return Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': 'Son tarix: ${s.name}',
      'dates': '${text(day)}/${text(DateTime(day.year, day.month, day.day + 1))}',
      'details': s.url,
    }).toString();
  }
}

class UniversityPage extends StatelessWidget {
  const UniversityPage(this.u, {super.key});
  final University u;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          _Mark(section: Section.shortlist, id: u.id, color: Colors.white),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: _Official(u.url),
      body: PageList(
        children: [
          Text(u.place, style: context.text.bodySmall),
          const SizedBox(height: 2),
          Text(u.name, style: context.text.headlineSmall),
          const SizedBox(height: 12),
          _Fit(universityMisses(u, store.profile!.studentPrefs)),
          const SizedBox(height: 14),
          _AiFit(kind: 'university', id: u.id),
          const SizedBox(height: 14),
          _Table([for (final (label, value) in universityFacts(u)) (label, value)]),
          _Text('Təhsil haqqı', u.tuitionNote),
          _Text('Müraciət haqqı', u.feeNote),
          _Text('İmtahanlar', u.exams),
          _Text('Tələblər', u.requirements),
          _Text('Son tarix', u.deadlineNote),
          _Text('Təqaüd imkanları', u.scholarshipsNote),
          _Text('İxtisaslar', u.fields.map((f) => Content.all.fields[f] ?? f).join(', ')),
          const SizedBox(height: 18),
          Text(_disclaimer, style: context.text.bodySmall),
        ],
      ),
    );
  }
}

List<(String, String)> universityFacts(University u) => [
  ('Təxmini illik xərc', costText(u.yearlyCost)),
  (
    'Təhsil haqqı, illik',
    switch ((u.tuitionMin, u.tuitionMax)) {
      (final a?, final b?) when a != b => '${euros(a)} – ${euros(b)}',
      (final a?, _) || (_, final a?) => euros(a),
      _ => 'Proqramdan asılı',
    },
  ),
  ('Yaşayış, aylıq', u.living == null ? '–' : '~${euros(u.living!)}'),
  (
    'Müraciət haqqı',
    switch (u.fee) {
      null => '–',
      0 => 'Pulsuz',
      final fee => '~${euros(fee)}',
    },
  ),
  ('IELTS', u.minIelts == null ? '–' : '${shortNumber(u.minIelts!)}+'),
  ('Tədris dili', u.language),
  ('Səviyyə', u.levels.map((l) => Content.all.levels[l] ?? l).join(', ')),
];

class _Official extends StatelessWidget {
  const _Official(this.url);
  final String url;

  @override
  Widget build(BuildContext context) => Material(
    color: context.look.card,
    shape: Border(top: BorderSide(color: context.look.line)),
    child: SafeArea(
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: EdgeInsets.fromLTRB(sideMargin(context), 10, sideMargin(context), 0),
        child: FilledButton.icon(
          onPressed: () => openLink(context, url),
          icon: const Icon(Icons.open_in_new_rounded, size: 20),
          label: const Text('Rəsmi səhifə'),
        ),
      ),
    ),
  );
}

class _Table extends StatelessWidget {
  const _Table(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rows)
        if (r.$2.isNotEmpty) r,
    ];
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (final (i, (label, value)) in shown.indexed) ...[
            if (i > 0) const Divider(),
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: Text(label, style: context.text.bodySmall)),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: Text(value, style: context.text.titleSmall)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Text extends StatelessWidget {
  const _Text(this.title, this.text);
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Heading(title, top: 20),
            Text(text, style: context.text.bodyLarge),
          ],
        );
}

/// "Do I fit?", answered by the assistant from the person's plan and profile.
class _AiFit extends StatefulWidget {
  const _AiFit({required this.kind, required this.id});
  final String kind;
  final String id;

  @override
  State<_AiFit> createState() => _AiFitState();
}

class _AiFitState extends State<_AiFit> with AiCalls {
  Map<String, dynamic>? _result;

  Future<void> _check() async {
    final reply = await askAi({
      'action': 'student_fit',
      'target': {'kind': widget.kind, 'id': widget.id},
    });
    if (reply != null && mounted) setState(() => _result = reply);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r == null)
          OutlinedButton.icon(onPressed: aiBusy ? null : _check, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('AI: mən uyğunammı?')),
        ...aiStatus(),
        if (r != null) ...[
          Notice(
            '${switch (r['verdict']) {
              'likely' => 'Böyük ehtimalla uyğunsan',
              'unlikely' => 'Çətin görünür',
              _ => 'Ola bilər, yoxla',
            }}. ${r['summary'] ?? ''}',
            icon: Icons.auto_awesome_rounded,
            color: switch (r['verdict']) {
              'likely' => context.look.good,
              'unlikely' => context.look.urgent,
              _ => context.look.soon,
            },
          ),
          Points('', texts(r['reasons'])),
          Points('Hazırlamalı olduqların', texts(r['prepare']), icon: Icons.checklist_rounded),
          Points('Rəsmi səhifədə dəqiqləşdir', texts(r['check']), icon: Icons.help_outline_rounded, color: context.look.soon),
        ],
      ],
    );
  }
}

/// Two or three universities side by side.
class ComparePage extends StatelessWidget {
  const ComparePage(this.universities, {super.key});
  final List<University> universities;

  @override
  Widget build(BuildContext context) {
    final prefs = StoreScope.of(context).profile!.studentPrefs;
    final facts = [for (final u in universities) universityFacts(u)];
    // The lowest number of a row is marked, when they differ.
    int? best(int? Function(University) read) {
      final values = [for (final u in universities) ?read(u)];
      if (values.length < 2 || values.toSet().length < 2) return null;
      return values.reduce((a, b) => a < b ? a : b);
    }

    final scores = <int, int? Function(University)>{0: (u) => u.yearlyCost?.min, 2: (u) => u.living, 3: (u) => u.fee};
    Widget cell(String text, {bool good = false, bool head = false}) => SizedBox(
      width: 168,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: head
                  ? context.text.titleSmall
                  : context.text.bodyMedium!.copyWith(color: good ? context.look.good : null, fontWeight: good ? FontWeight.w600 : null),
            ),
            if (good) Text('Ən sərfəli', style: context.text.labelSmall!.copyWith(color: context.look.good)),
          ],
        ),
      ),
    );
    Widget row(String label, List<Widget> cells) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text(label, style: context.text.bodySmall),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: cells),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Müqayisə')),
      body: PageList(
        children: [
          Panel(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final u in universities) cell(u.name, head: true)]),
                  row('Yer', [for (final u in universities) cell(u.place)]),
                  for (var i = 0; i < facts.first.length; i++)
                    row(facts.first[i].$1, [
                      for (final (j, u) in universities.indexed)
                        cell(facts[j][i].$2, good: scores[i] != null && best(scores[i]!) != null && scores[i]!(u) == best(scores[i]!)),
                    ]),
                  row('İmtahanlar', [for (final u in universities) cell(u.exams.isEmpty ? '–' : u.exams)]),
                  row('Tələblər', [for (final u in universities) cell(u.requirements.isEmpty ? '–' : u.requirements)]),
                  row('Son tarix', [for (final u in universities) cell(u.deadlineNote.isEmpty ? '–' : u.deadlineNote)]),
                  if (prefs.any)
                    row('Mənim planıma görə', [
                      for (final u in universities) cell(universityMisses(u, prefs).isEmpty ? 'Uyğundur' : universityMisses(u, prefs).join(', ')),
                    ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(_disclaimer, style: context.text.bodySmall),
        ],
      ),
    );
  }
}
