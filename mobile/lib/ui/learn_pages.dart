import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/filters.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'local_pages.dart';
import 'opportunity_card.dart';
import 'questions.dart';
import 'shell.dart';

/// Colour and icon of a guide, by its address on the site.
(Color, IconData) _guideLook(String slug) => switch (slug) {
  'youth-exchange' => (const Color(0xFFB84604), Icons.groups_rounded),
  'motivation-letter' => (const Color(0xFF0060CC), Icons.edit_note_rounded),
  'sending-organisation' => (const Color(0xFF6A3AC2), Icons.handshake_rounded),
  'visa-documents' => (const Color(0xFF00707F), Icons.flight_takeoff_rounded),
  _ => (const Color(0xFF00702E), Icons.menu_book_rounded),
};

class _GuideMark extends StatelessWidget {
  const _GuideMark(this.slug, {this.size = 48});
  final String slug;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = _guideLook(slug);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(icon, size: size * 0.56, color: Colors.white),
    );
  }
}

/// "3 dəq oxu", or that it was read.
class _ReadTime extends StatelessWidget {
  const _ReadTime(this.guide);
  final Guide guide;

  @override
  Widget build(BuildContext context) => StoreScope.of(context).readGuides.contains(guide.slug)
      ? IconLine(Icons.check_circle_rounded, 'Oxudun', color: context.look.good)
      : IconLine(Icons.schedule_rounded, '${guide.minutes} dəq oxu');
}

/// Guides side by side on the first page, the unread ones first.
class GuideStrip extends StatelessWidget {
  const GuideStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final read = StoreScope.of(context).readGuides;
    final guides = [...Content.all.guides.where((g) => !read.contains(g.slug)), ...Content.all.guides.where((g) => read.contains(g.slug))];
    final width = 208 * MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35).scale(1);
    return Strip(
      children: [
        for (final g in guides)
          SizedBox(
            width: width,
            child: Panel(
              onTap: () => openPage<void>(context, GuidePage(g)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _GuideMark(g.slug),
                      const SizedBox(height: 14),
                      Text(g.title, style: context.text.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _ReadTime(g),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Guides one under another; without [kind], all of them.
class GuideLinks extends StatelessWidget {
  const GuideLinks({super.key, this.kind, this.except, this.atHome = false});
  final String? kind;
  final String? except;

  /// Nobody needs a visa or a sending organisation at home.
  final bool atHome;

  @override
  Widget build(BuildContext context) {
    var guides = Content.all.guides.where((g) => g.slug != except && !(atHome && const {'visa-documents', 'sending-organisation'}.contains(g.slug))).toList();
    if (kind != null) {
      // The guide for this kind first, then the general ones.
      guides = (guides.where((g) => g.kinds.contains(kind)).toList()..sort((a, b) => a.kinds.length - b.kinds.length)).take(2).toList();
    }
    return Column(
      children: [
        for (final (i, g) in guides.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: GuideCard(g),
          ),
      ],
    );
  }
}

class GuideCard extends StatelessWidget {
  const GuideCard(this.guide, {super.key});
  final Guide guide;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
    onTap: () => openPage<void>(context, GuidePage(guide)),
    child: Row(
      children: [
        _GuideMark(guide.slug, size: 44),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(guide.title, style: context.text.titleSmall),
              const SizedBox(height: 4),
              _ReadTime(guide),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, size: 20, color: context.look.muted),
      ],
    ),
  );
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
          const Heading('Addım-addım bələdçilər', top: 4),
          const GuideLinks(),
          const Heading('Proqramlar'),
          LinkPanel([
            LinkRow(
              icon: Icons.volunteer_activism_rounded,
              title: 'Azərbaycanda könüllülük',
              subtitle: '${Content.all.localPrograms.length} yerli proqram, şərtləri ilə',
              onTap: () => openPage<void>(context, const LocalProgramsPage()),
            ),
          ]),
          const SizedBox(height: 12),
          for (final p in Content.all.programs)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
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

class GuidePage extends StatefulWidget {
  const GuidePage(this.guide, {super.key});
  final Guide guide;

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  final _scroll = ScrollController();
  final _read = ValueNotifier(0.0);
  final _end = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scrolled);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _read.dispose();
    super.dispose();
  }

  /// The bar is full where the text ends, not at the links under it.
  void _scrolled() {
    final position = _scroll.position;
    _read.value = position.maxScrollExtent <= 0 ? 1 : (position.pixels / position.maxScrollExtent).clamp(0, 1);
    final end = _end.currentContext?.findRenderObject();
    if (end is RenderBox && end.localToGlobal(Offset.zero).dy < MediaQuery.sizeOf(context).height) {
      StoreScope.read(context).markRead(widget.guide.slug);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = widget.guide;
    return Scaffold(
      appBar: AppBar(
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: ExcludeSemantics(
            child: ValueListenableBuilder(
              valueListenable: _read,
              builder: (_, read, _) => LinearProgressIndicator(value: read, minHeight: 4, color: sun, backgroundColor: Colors.white24),
            ),
          ),
        ),
      ),
      body: PageList(
        controller: _scroll,
        children: [
          Row(
            children: [
              _GuideMark(guide.slug, size: 56),
              const SizedBox(width: 14),
              Expanded(child: _ReadTime(guide)),
            ],
          ),
          const SizedBox(height: 16),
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
          SizedBox(key: _end),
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
          for (final o in open) Padding(key: ValueKey(o.id), padding: const EdgeInsets.only(bottom: 12), child: OpportunityCard(o)),
          Questions(scope: 'program:${program.slug}'),
        ],
      ),
    );
  }
}
