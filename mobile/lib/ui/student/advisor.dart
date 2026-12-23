import 'package:material_ui/material_ui.dart';

import '../../data/dates.dart';
import '../../data/store.dart';
import '../../data/student.dart';
import '../../theme.dart';
import '../ai_pages.dart';
import '../common.dart';
import 'catalogue.dart';

/// The AI advisor: a personal plan, questions, and a review of an essay.
class Advisor extends StatefulWidget {
  const Advisor({super.key, required this.onPlan});

  /// Opens "Mənim planım".
  final VoidCallback onPlan;

  @override
  State<Advisor> createState() => _AdvisorState();
}

class _AdvisorState extends State<Advisor> with AutomaticKeepAliveClientMixin {
  String _mode = 'plan';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PageList(
      children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: 'plan', label: Text('Plan')), ButtonSegment(value: 'ask', label: Text('Sual')), ButtonSegment(value: 'review', label: Text('Esse'))],
          selected: {_mode},
          onSelectionChanged: (m) => setState(() => _mode = m.first),
        ),
        const SizedBox(height: 8),
        Text('Sənin məlumatlarına və kataloqa əsaslanır. Qərar verməzdən əvvəl rəsmi səhifəni yoxla.', style: context.text.bodySmall),
        const SizedBox(height: 16),
        // Kept alive, so changing the mode loses nothing.
        Offstage(offstage: _mode != 'plan', child: _PlanMode(widget.onPlan)),
        Offstage(offstage: _mode != 'ask', child: const _AskMode()),
        Offstage(offstage: _mode != 'review', child: const _ReviewMode()),
      ],
    );
  }
}

/// Opens a scholarship or university the assistant named; only ones from the catalogue are shown.
({String name, String place, VoidCallback open})? _target(BuildContext context, String kind, Object? id) {
  final store = StoreScope.of(context);
  if (kind == 'scholarship') {
    final s = store.scholarships.where((s) => s.id == id).firstOrNull;
    return s == null ? null : (name: s.name, place: s.country, open: () => openPage<void>(context, ScholarshipPage(s)));
  }
  final u = store.universities.where((u) => u.id == id).firstOrNull;
  return u == null ? null : (name: u.name, place: '${u.place}, ${costText(u.yearlyCost)}', open: () => openPage<void>(context, UniversityPage(u)));
}

class _PlanMode extends StatefulWidget {
  const _PlanMode(this.onPlan);
  final VoidCallback onPlan;

  @override
  State<_PlanMode> createState() => _PlanModeState();
}

class _PlanModeState extends State<_PlanMode> with AiCalls {
  /// The last plan is kept, so opening it again costs no request and works offline.
  late Map<String, dynamic>? _last = switch (StoreScope.read(context).kept('plan')) { final Map<String, dynamic> m => m, _ => null };

  Future<void> _build() async {
    final store = StoreScope.read(context);
    final plan = await askAi({'action': 'student_plan'});
    if (plan == null || !mounted) return;
    final last = {'at': store.now.toIso8601String(), 'plan': plan};
    store.keep('plan', last);
    setState(() => _last = last);
  }

  @override
  Widget build(BuildContext context) {
    final plan = (_last?['plan'] as Map?)?.cast<String, dynamic>();
    final at = DateTime.tryParse('${_last?['at']}');
    Widget picks(String title, String kind) {
      final list = [for (final r in maps(plan?['${kind == 'scholarship' ? 'scholarships' : 'universities'}'])) if (_target(context, kind, r['id']) case final t?) (t, '${r['why'] ?? ''}')];
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(title),
          for (final (t, why) in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: t.open,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.name, style: context.text.titleSmall),
                    Text(t.place, style: context.text.bodySmall),
                    const SizedBox(height: 6),
                    Text(why, style: context.text.bodyMedium),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Səviyyən, ixtisasın, IELTS, büdcə və "Haqqımda" mətninə görə sənə uyğun təqaüd, universitet və addımları seçir.', style: context.text.bodyMedium),
        const SizedBox(height: 12),
        if (!StoreScope.of(context).profile!.studentPrefs.any) ...[
          Notice('Daha dəqiq nəticə üçün əvvəlcə "Mənim planım"ı doldur.', button: 'Mənim planım', onPressed: widget.onPlan),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(onPressed: aiBusy ? null : _build, icon: const Icon(Icons.auto_awesome_rounded), label: Text(plan == null ? 'Planımı qur' : 'Yenidən')),
        ...aiStatus(),
        if (plan != null && !aiBusy) ...[
          const SizedBox(height: 16),
          if (at != null) Text('Son plan: ${formatMoment(at)}', style: context.text.bodySmall),
          const SizedBox(height: 6),
          Text('${plan['summary'] ?? ''}', style: context.text.bodyLarge),
          picks('Tövsiyə olunan təqaüdlər', 'scholarship'),
          picks('Tövsiyə olunan universitetlər', 'university'),
          if (maps(plan['next_steps']).isNotEmpty) const Heading('Növbəti addımlar'),
          for (final step in maps(plan['next_steps']))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${step['when'] ?? ''}', style: context.text.labelMedium!.copyWith(color: context.colors.primary)),
                  Text('${step['action'] ?? ''}', style: context.text.bodyMedium),
                ],
              ),
            ),
          Points('Diqqət et', texts(plan['risks']), icon: Icons.warning_amber_rounded, color: context.look.soon),
        ],
      ],
    );
  }
}

class _AskMode extends StatefulWidget {
  const _AskMode();

  @override
  State<_AskMode> createState() => _AskModeState();
}

class _AskModeState extends State<_AskMode> with AiCalls {
  static const _examples = [
    'IELTS 6.0 ilə Avropada magistr oxumaq mümkündür?',
    'Hansı təqaüdlər təhsil haqqını tam ödəyir?',
    'Motivasiya məktubuna nə vaxt başlamalıyam?',
  ];
  final _question = TextEditingController();
  final _thread = <(String, Map<String, dynamic>)>[];

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask([String? text]) async {
    final question = (text ?? _question.text).trim();
    if (question.isEmpty) return;
    _question.text = question;
    final answer = await askAi({'action': 'student_ask', 'question': question});
    if (answer == null || !mounted) return;
    setState(() {
      _thread.add((question, answer));
      _question.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (q, a) in _thread) ...[
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(left: 40, bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: context.colors.secondaryContainer, borderRadius: BorderRadius.circular(16)),
            child: Text(q, style: context.text.bodyMedium!.copyWith(color: context.colors.onSecondaryContainer)),
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText('${a['answer'] ?? ''}', style: context.text.bodyMedium),
              for (final r in maps(a['related']))
                if (_target(context, '${r['kind']}', r['id']) case final t?)
                  TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: t.open, child: Text(t.name)),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
      ...aiStatus(),
      if (aiBusy) const SizedBox(height: 14),
      TextField(
        controller: _question,
        minLines: 2,
        maxLines: 5,
        maxLength: 600,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Xaricdə təhsil, təqaüd və müraciətlə bağlı sualını yaz…', counterText: ''),
      ),
      const SizedBox(height: 10),
      FilledButton(onPressed: aiBusy ? null : _ask, child: const Text('Soruş')),
      const SizedBox(height: 14),
      for (final example in _thread.isEmpty ? _examples : texts(_thread.last.$2['follow_up']))
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
            onPressed: aiBusy ? null : () => setState(() => _question.text = example),
            child: Text(example),
          ),
        ),
    ],
  );
}

class _ReviewMode extends StatefulWidget {
  const _ReviewMode();

  @override
  State<_ReviewMode> createState() => _ReviewModeState();
}

class _ReviewModeState extends State<_ReviewMode> with AiCalls {
  final _text = TextEditingController();

  /// "scholarship:id" or "university:id"
  String? _for;
  Map<String, dynamic>? _review;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_text.text.trim().length < 50) return showMessage(context, 'Mətn çox qısadır (ən azı 50 simvol).');
    final target = _for?.split(':');
    final reply = await askAi({
      'action': 'student_review',
      'text': _text.text,
      if (target != null) 'target': {'kind': target.first, 'id': target.last},
    });
    if (reply != null && mounted) setState(() => _review = reply);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickField(
          label: 'Kimə yazırsan?',
          none: 'Ümumi (konkret yer yoxdur)',
          options: {for (final s in store.scholarships) 'scholarship:${s.id}': s.name, for (final u in store.universities) 'university:${u.id}': u.name},
          value: _for,
          onChanged: (v) => setState(() => _for = v),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _text,
          minLines: 8,
          maxLines: 16,
          maxLength: 12000,
          decoration: const InputDecoration(hintText: 'Motivasiya məktubunu və ya esseni bura yapışdır…', counterText: ''),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: aiBusy ? null : _send, child: const Text('Yoxla')),
        ...aiStatus(),
        if (_review != null && !aiBusy) ReviewResult(_review!),
      ],
    );
  }
}
