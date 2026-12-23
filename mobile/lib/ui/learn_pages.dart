import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/filters.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'opportunity_card.dart';
import 'questions.dart';
import 'shell.dart';

/// Links to guides; without [kind], all of them.
class GuideLinks extends StatelessWidget {
  const GuideLinks({super.key, this.kind, this.except});
  final String? kind;
  final String? except;

  @override
  Widget build(BuildContext context) {
    var guides = Content.all.guides.where((g) => g.slug != except).toList();
    if (kind != null) {
      // The guide for this kind first, then the general ones.
      guides = (guides.where((g) => g.kinds.contains(kind)).toList()..sort((a, b) => a.kinds.length - b.kinds.length)).take(2).toList();
    }
    return LinkPanel([
      for (final g in guides)
        LinkRow(icon: Icons.menu_book_rounded, title: g.title, subtitle: '${g.minutes} dəq oxu', onTap: () => openPage<void>(context, GuidePage(g))),
    ]);
  }
}

class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bələdçilər')),
      body: PageList(
        children: [
          Text('Proqramlar necə işləyir, necə müraciət edilir, səfərə necə hazırlaşmalı.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          const Heading('Addım-addım bələdçilər', top: 18),
          const GuideLinks(),
          const Heading('Proqramlar'),
          for (final p in Content.all.programs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () => openPage<void>(context, ProgramPage(p)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProgramMark(p.name, height: 28),
                    const SizedBox(height: 10),
                    Text(p.name, style: context.text.titleMedium),
                    Text(p.tagline, style: context.text.bodyMedium),
                    const SizedBox(height: 6),
                    Text(_openText(store.opportunities.where((o) => o.program == p.name && store.isOpen(o)).length), style: context.text.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _openText(int n) => n == 0 ? 'Hazırda açıq fürsət yoxdur' : '$n açıq fürsət';

class GuidePage extends StatelessWidget {
  const GuidePage(this.guide, {super.key});
  final Guide guide;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: PageList(
      children: [
        Text('${guide.minutes} dəq oxu', style: context.text.bodySmall),
        const SizedBox(height: 4),
        Text(guide.title, style: context.text.headlineSmall),
        const SizedBox(height: 10),
        Text(guide.summary, style: context.text.bodyLarge!.copyWith(color: context.look.muted)),
        for (final s in guide.sections) ...[
          Heading(s.title),
          for (final (i, p) in s.paragraphs.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Text(p, style: context.text.bodyLarge),
            ),
        ],
        const Heading('Rəsmi mənbələr'),
        LinkPanel([for (final l in guide.links) LinkRow(icon: Icons.public_rounded, title: l.label, outside: true, onTap: () => openLink(context, l.url))]),
        const SizedBox(height: 20),
        FilledButton(
          // A guide about one kind leads to that kind, a general one to the whole list.
          onPressed: () => Shell.open(context, Shell.list, filters: Filters(kind: guide.kinds.length == 1 ? guide.kinds.single : null)),
          child: const Text('Uyğun fürsətlərə bax'),
        ),
        const Heading('Digər bələdçilər'),
        GuideLinks(except: guide.slug),
      ],
    ),
  );
}

class ProgramPage extends StatelessWidget {
  const ProgramPage(this.program, {super.key});
  final ProgramInfo program;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final open = sortByDeadline(store.opportunities.where((o) => o.program == program.name && store.isOpen(o)), store.now);
    return Scaffold(
      appBar: AppBar(),
      body: PageList(
        children: [
          Align(alignment: Alignment.centerLeft, child: ProgramMark(program.name, height: 40)),
          const SizedBox(height: 14),
          Text(program.name, style: context.text.headlineSmall),
          Text(program.tagline, style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          const SizedBox(height: 14),
          Text(program.about, style: context.text.bodyLarge),
          for (final (label, value) in [('Kimlər üçün', program.who), ('Xərclər', program.costs)]) ...[
            const SizedBox(height: 14),
            Text(label, style: context.text.titleSmall),
            const SizedBox(height: 2),
            Text(value, style: context.text.bodyMedium),
          ],
          const SizedBox(height: 16),
          LinkPanel([LinkRow(icon: Icons.public_rounded, title: 'Rəsmi sayt', outside: true, onTap: () => openLink(context, program.url))]),
          Heading(_openText(open.length)),
          for (final o in open)
            Padding(
              key: ValueKey(o.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: OpportunityCard(o, showDeadline: true),
            ),
          Questions(scope: 'program:${program.slug}'),
        ],
      ),
    );
  }
}
