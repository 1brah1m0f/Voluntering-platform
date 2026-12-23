import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'common.dart';

/// Questions and answers under an opening or a programme.
class Questions extends StatelessWidget {
  const Questions({super.key, required this.scope});
  final String scope;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Kept(
      // Starred questions differ between accounts.
      key: ValueKey((scope, store.userId)),
      name: 'questions/$scope',
      load: () => store.backend.questions(scope),
      builder: (context, data, error, reload) {
        final list = (data as List?)?.cast<Map<String, dynamic>>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading('Sual-cavab', link: 'Sual ver', onLink: () => store.signedIn ? _ask(context, reload) : openAuth(context)),
            if (list == null)
              Text(error ?? 'Yüklənir…', style: context.text.bodySmall)
            else if (list.isEmpty)
              Text('Hələ sual yoxdur.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
            for (final q in list ?? const <Map<String, dynamic>>[])
              Padding(
                key: ValueKey(q['id']),
                padding: const EdgeInsets.only(bottom: 10),
                child: _Question(q, reload),
              ),
          ],
        );
      },
    );
  }

  Future<void> _ask(BuildContext context, Future<void> Function() reload) async {
    final question = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _WriteSheet(title: 'Sual ver', action: 'Göndər', withTitle: true),
    );
    if (question == null || !context.mounted) return;
    if (await attempt(context, () => StoreScope.read(context).backend.ask(scope, question.$1, question.$2))) await reload();
  }
}

class _Question extends StatelessWidget {
  const _Question(this.q, this.reload);
  final Map<String, dynamic> q;
  final Future<void> Function() reload;

  static String _when(Object? at) => switch (DateTime.tryParse('$at')) { final DateTime t => formatDate(t.toLocal()), _ => '' };

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final answers = (q['answers'] as List).cast<Map<String, dynamic>>();
    final starred = q['starred'] == true;
    return Panel(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text('${q['title']}', style: context.text.titleSmall),
        subtitle: Text('${q['author_name']}, ${_when(q['created_at'])}, ${answers.length} cavab', style: context.text.bodySmall),
        children: [
          Text('${q['body']}', style: context.text.bodyMedium),
          for (final a in answers) ...[
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(color: context.look.page, borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${a['author_name']}', style: context.text.labelMedium),
                    const SizedBox(height: 2),
                    Text('${a['body']}', style: context.text.bodyMedium),
                  ],
                ),
              ),
            ),
          ],
          Row(
            children: [
              TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => _answer(context), child: const Text('Cavab yaz')),
              const Spacer(),
              TextButton.icon(
                onPressed: () async {
                  if (!store.signedIn) return openAuth(context);
                  if (await attempt(context, () => store.backend.star('${q['id']}', !starred))) await reload();
                },
                icon: Icon(starred ? Icons.star_rounded : Icons.star_border_rounded, color: starred ? context.look.soon : null),
                label: Text('${q['stars']}', semanticsLabel: '${starred ? 'Ulduzu götür' : 'Sualı ulduzla'}, ${q['stars']}'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _answer(BuildContext context) async {
    final store = StoreScope.read(context);
    if (!store.signedIn) return openAuth(context);
    final answer = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _WriteSheet(title: 'Cavab yaz', action: 'Göndər', withTitle: false),
    );
    if (answer == null || !context.mounted) return;
    if (await attempt(context, () => store.backend.answer('${q['id']}', answer.$2))) await reload();
  }
}

class _WriteSheet extends StatefulWidget {
  const _WriteSheet({required this.title, required this.action, required this.withTitle});
  final String title;
  final String action;
  final bool withTitle;

  @override
  State<_WriteSheet> createState() => _WriteSheetState();
}

class _WriteSheetState extends State<_WriteSheet> {
  final _title = TextEditingController();
  final _body = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _ready => _body.text.trim().isNotEmpty && (!widget.withTitle || _title.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text('Adınla birlikdə hamıya görünəcək.', style: context.text.bodySmall),
        const SizedBox(height: 14),
        if (widget.withTitle) ...[
          TextField(
            controller: _title,
            autofocus: true,
            maxLength: 160,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Sualın başlığı', counterText: ''),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _body,
          autofocus: !widget.withTitle,
          minLines: 3,
          maxLines: 8,
          maxLength: 3000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: widget.withTitle ? 'Sualını ətraflı yaz' : 'Cavabın', counterText: ''),
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: Listenable.merge([_title, _body]),
          builder: (context, _) => FilledButton(
            onPressed: _ready ? () => Navigator.pop(context, (_title.text.trim(), _body.text.trim())) : null,
            child: Text(widget.action),
          ),
        ),
      ],
    ),
  );
}
