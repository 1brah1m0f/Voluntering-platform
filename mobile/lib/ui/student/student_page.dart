import 'package:material_ui/material_ui.dart';

import '../../data/content.dart';
import '../../data/section.dart';
import '../../data/store.dart';
import '../../data/student.dart';
import '../../theme.dart';
import '../common.dart';
import '../learn_pages.dart';
import 'advisor.dart';
import 'catalogue.dart';

/// Studying abroad: roadmap, scholarships, universities, the person's plan and the AI advisor.
class StudentPage extends StatefulWidget {
  const StudentPage({super.key});

  @override
  State<StudentPage> createState() => StudentPageState();
}

class StudentPageState extends State<StudentPage> with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: 5, vsync: this);

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Xaricdə təhsil'),
      bottom: TabBar(
        controller: tabs,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: const [
          Tab(text: 'Yol xəritəsi'),
          Tab(text: 'Təqaüdlər'),
          Tab(text: 'Universitetlər'),
          Tab(text: 'Mənim planım'),
          Tab(text: 'AI məsləhətçi'),
        ],
      ),
    ),
    body: TabBarView(
      controller: tabs,
      children: [
        _Roadmap(onTab: tabs.animateTo),
        const ScholarshipList(),
        const UniversityList(),
        _Plan(onTab: tabs.animateTo),
        Advisor(onPlan: () => tabs.animateTo(3)),
      ],
    ),
  );
}

/// Ids of the finished steps: the automatic ones that are met, and the rest as ticked by hand.
Set<String> doneSteps(Store store) {
  final auto = autoSteps(store.profile!.studentPrefs, store.shortlist.values, store.savedScholarships.values);
  return {
    for (final id in store.profile!.roadmap)
      if (!auto.containsKey(id)) id,
    for (final MapEntry(key: id, value: met) in auto.entries)
      if (met) id,
  };
}

class _Roadmap extends StatelessWidget {
  const _Roadmap({required this.onTab});
  final ValueChanged<int> onTab;

  /// The tab where a step is done.
  static const _tabs = {
    'goal': 3,
    'language': 3,
    'budget': 3,
    'submit': 3,
    'shortlist': 2,
    'decide': 2,
    'scholarships': 1,
    'essay': 4,
    'cv': 4,
    'interview': 4,
  };

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final phases = Content.all.roadmap;
    final done = doneSteps(store);
    final steps = [for (final p in phases) ...p.steps];
    final next = steps.where((s) => !done.contains(s.id)).firstOrNull;
    final current = phases.indexWhere((p) => p.steps.any((s) => !done.contains(s.id)));
    return PageList(
      onRefresh: store.refresh,
      children: [
        Text('${done.length}/${steps.length} addım tamamlanıb', style: context.text.titleLarge),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: done.length / steps.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: context.look.line,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          next == null ? 'Hamısı tamamlandı, uğurlar!' : 'Növbəti addım: ${next.title}',
          style: context.text.bodyMedium!.copyWith(color: context.look.muted),
        ),
        const SizedBox(height: 16),
        for (final (i, phase) in phases.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                key: PageStorageKey(phase.title),
                shape: const Border(),
                initiallyExpanded: i == (current < 0 ? 0 : current),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: Text(phase.title, style: context.text.titleMedium),
                subtitle: Text('${phase.when}, ${phase.steps.where((s) => done.contains(s.id)).length}/${phase.steps.length}', style: context.text.bodySmall),
                children: [for (final s in phase.steps) _step(context, store, s, done.contains(s.id))],
              ),
            ),
          ),
      ],
    );
  }

  Widget _step(BuildContext context, Store store, ({String id, String title, String text}) s, bool done) {
    final hint = autoHints[s.id];
    final tab = _tabs[s.id];
    Future<void> tick() {
      final ticked = store.profile!.roadmap;
      return attempt(
        context,
        () => store.updateProfile({
          'roadmap': ticked.contains(s.id)
              ? [
                  for (final t in ticked)
                    if (t != s.id) t,
                ]
              : [...ticked, s.id],
        }),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hint == null)
            Checkbox(value: done, semanticLabel: s.title, onChanged: (_) => tick())
          else
            SizedBox.square(
              dimension: 48,
              child: Icon(
                done ? Icons.check_circle_rounded : Icons.motion_photos_auto_outlined,
                color: done ? context.look.good : context.look.muted,
                semanticLabel: done ? 'Tamamlanıb' : 'Avtomatik',
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Text(s.title, style: context.text.titleSmall!.copyWith(color: done ? context.look.muted : null)),
                const SizedBox(height: 2),
                Text(s.text, style: context.text.bodyMedium),
                if (hint != null && !done) ...[const SizedBox(height: 4), Text(hint, style: context.text.bodySmall)],
                if (tab != null)
                  TextButton(style: flatButton, onPressed: () => onTab(tab), child: const Text('Aç'))
                else if (s.id == 'visa')
                  TextButton(
                    style: flatButton,
                    onPressed: () => openPage<void>(context, GuidePage(Content.all.guide('visa-documents')!)),
                    child: const Text('Bələdçini aç'),
                  )
                else
                  const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Level, field, IELTS and budget, what fits them, and everything saved with its deadlines.
class _Plan extends StatefulWidget {
  const _Plan({required this.onTab});
  final ValueChanged<int> onTab;

  @override
  State<_Plan> createState() => _PlanState();
}

class _PlanState extends State<_Plan> {
  /// While the finger is on the slider.
  double? _budget;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final prefs = store.profile!.studentPrefs;
    Future<void> set(String key, Object? value) => attempt(
      context,
      () => store.updateProfile({
        'student_prefs': {...prefs.row, key: value}..removeWhere((_, v) => v == null),
      }),
    );

    final universities = [
      for (final u in store.universities)
        if (store.shortlist.containsKey(u.id)) u,
    ];
    final scholarships = [
      for (final s in store.scholarships)
        if (store.savedScholarships.containsKey(s.id)) s,
    ];
    final list = [
      for (final s in scholarships) (closes: closingOf(s, store.now), scholarship: s, university: null as University?),
      for (final u in universities) (closes: ClosingTime.of(closes: u.closesMonth, now: store.now), scholarship: null as Scholarship?, university: u),
    ]..sort((a, b) => a.closes.order.compareTo(b.closes.order));
    final fees = universities.fold(0, (sum, u) => sum + (u.fee ?? 0));
    final costs = [for (final u in universities) ?u.yearlyCost];
    final fitUniversities = store.universities.where((u) => universityMisses(u, prefs).isEmpty).length;
    final fitScholarships = store.scholarships.where((s) => scholarshipMisses(s, prefs).isEmpty).length;
    final budget = _budget ?? prefs.budget.toDouble();

    return PageList(
      children: [
        Text('Bununla sənə uyğun təqaüd və universitetləri işarələyirik.', style: context.text.bodySmall),
        const SizedBox(height: 14),
        PickField(label: 'Səviyyə', options: Content.all.levels, value: prefs.level, onChanged: (v) => set('level', v)),
        const SizedBox(height: 14),
        PickField(label: 'İxtisas', options: Content.all.fields, value: prefs.field, none: 'İstənilən ixtisas', onChanged: (v) => set('field', v)),
        const SizedBox(height: 14),
        PickField(
          label: 'IELTS balın',
          options: {
            for (final n in const [5.0, 5.5, 6.0, 6.5, 7.0, 7.5, 8.0]) '$n': n.toStringAsFixed(1),
          },
          value: prefs.ielts == 0 ? null : '${prefs.ielts}',
          none: 'Hələ yoxdur',
          onChanged: (v) => set('ielts', v == null ? null : double.parse(v)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: Text('İllik büdcə', style: context.text.titleSmall)),
            Text(
              budget == 0 ? 'Seçilməyib' : euros(budget.round()),
              style: context.text.titleSmall!.copyWith(color: budget == 0 ? context.look.muted : context.colors.primary),
            ),
          ],
        ),
        Slider(
          value: budget,
          max: 60000,
          divisions: 60,
          semanticFormatterCallback: (v) => euros(v.round()),
          onChanged: (v) => setState(() => _budget = v),
          onChangeEnd: (v) async {
            await set('budget', v == 0 ? null : v.round());
            if (mounted) setState(() => _budget = null);
          },
        ),
        const SizedBox(height: 8),
        if (prefs.any)
          LinkPanel([
            LinkRow(icon: Icons.account_balance_rounded, title: 'Sənə uyğun $fitUniversities universitet', onTap: () => widget.onTab(2)),
            LinkRow(icon: Icons.workspace_premium_rounded, title: 'Sənə uyğun $fitScholarships təqaüd', onTap: () => widget.onTab(1)),
          ]),
        const Heading('Mənim siyahım'),
        if (list.isEmpty)
          const Notice('Təqaüdləri yadda saxla və universitetləri siyahına əlavə et, son tarixləri burada görünəcək.', icon: Icons.bookmark_add_outlined),
        for (final item in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MineCard(closes: item.closes, scholarship: item.scholarship, university: item.university),
          ),
        if (universities.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Müraciət haqları cəmi: ${fees == 0 ? euros(0) : '~${euros(fees)}'}', style: context.text.bodyMedium),
          if (costs.isNotEmpty)
            Text(
              'İlk il təxmini xərc: ${euros(costs.map((c) => c.min).reduce((a, b) => a < b ? a : b))} – ${euros(costs.map((c) => c.max).reduce((a, b) => a > b ? a : b))}',
              style: context.text.bodyMedium,
            ),
        ],
      ],
    );
  }
}

class _MineCard extends StatelessWidget {
  const _MineCard({required this.closes, this.scholarship, this.university});
  final ClosingTime closes;
  final Scholarship? scholarship;
  final University? university;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final (section, id, name) = scholarship != null
        ? (Section.savedScholarships, scholarship!.id, scholarship!.name)
        : (Section.shortlist, university!.id, university!.name);
    final status = (scholarship != null ? store.savedScholarships : store.shortlist)[id]!;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 6),
      onTap: () => openPage<void>(context, scholarship != null ? ScholarshipPage(scholarship!) : UniversityPage(university!)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(scholarship != null ? 'Təqaüd' : 'Universitet', style: context.text.bodySmall),
          Text(name, style: context.text.titleMedium),
          const SizedBox(height: 6),
          ClosingLine(closes),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PopupMenuButton<String>(
                    tooltip: 'Statusu dəyiş',
                    initialValue: status,
                    onSelected: (s) => attempt(context, () => store.change(Change.update(section, id, {'status': s}))),
                    itemBuilder: (_) => [for (final MapEntry(key: s, value: label) in studentStatuses.entries) PopupMenuItem(value: s, child: Text(label))],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(studentStatuses[status]!, style: context.text.labelLarge!.copyWith(color: context.colors.primary)),
                          ),
                          Icon(Icons.expand_more_rounded, color: context.colors.primary),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Siyahıdan çıxar',
                icon: Icon(Icons.delete_outline_rounded, color: context.look.muted),
                onPressed: () => attempt(context, () => store.change(Change.delete(section, id))),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
