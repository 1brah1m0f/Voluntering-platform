import 'package:material_ui/material_ui.dart';

import '../data/filters.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'common.dart';
import 'opportunity_card.dart';
import 'shell.dart';
import 'story.dart';

/// The person's own list, with the state of each application.
class SavedPage extends StatefulWidget {
  const SavedPage({super.key});

  @override
  State<SavedPage> createState() => _SavedPageState();
}

class _SavedPageState extends State<SavedPage> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = sortByDeadline(store.opportunities.where((o) => store.saved.containsKey(o.id)), store.now);
    int count(String status) => mine.where((o) => store.saved[o.id]!.status == status).length;
    // The chosen status can become empty while it is open.
    final status = _status != null && count(_status!) > 0 ? _status : null;
    final shown = mine.where((o) => status == null || store.saved[o.id]!.status == status).toList();
    final margin = sideMargin(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Siyahım')),
      body: RefreshIndicator(
        onRefresh: store.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(margin, 14, margin, 24),
          children: [
            if (!store.signedIn && mine.isNotEmpty) ...[const _OnlyHere(), const SizedBox(height: 14)],
            if (store.waiting > 0) ...[const WaitingNote(), const SizedBox(height: 14)],
            if (mine.isEmpty)
              EmptyNote(
                icon: Icons.bookmark_border_rounded,
                title: 'Siyahın boşdur',
                text: 'Bəyəndiyin fürsəti saxla, son tarixini xatırladaq.',
                button: 'Fürsətlərə bax',
                onPressed: () => Shell.open(context, Shell.list),
              )
            else ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(label: Text('Hamısı ${mine.length}'), selected: status == null, onSelected: (_) => setState(() => _status = null)),
                  for (final MapEntry(key: id, value: name) in statuses.entries)
                    if (count(id) > 0) ChoiceChip(label: Text('$name ${count(id)}'), selected: status == id, onSelected: (_) => setState(() => _status = id)),
                ],
              ),
              const SizedBox(height: 10),
              for (final o in shown)
                Padding(
                  key: ValueKey(o.id),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OpportunityCard(
                    o,
                    footer: _Footer(item: o, entry: store.saved[o.id]!),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.item, required this.entry});
  final Opportunity item;
  final SavedEntry entry;

  @override
  Widget build(BuildContext context) {
    final steps = checklistFor(item, accepted: false);
    final done = steps.keys.where(entry.checklist.contains).length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (entry.status == 'saved') ...[
            Text('Hazırlıq: ${steps.length} addımdan $done hazırdır', style: context.text.bodySmall),
            const SizedBox(height: 10),
          ],
          PopupMenuButton<String>(
            tooltip: 'Statusu dəyiş',
            initialValue: entry.status,
            onSelected: (status) async {
              if (await attempt(context, () => StoreScope.read(context).setStatus(item.id, status)) && context.mounted) {
                offerStory(context, item, status);
              }
            },
            itemBuilder: (_) => [for (final MapEntry(key: id, value: name) in statuses.entries) PopupMenuItem(value: id, child: Text(name))],
            child: _StatusLabel(entry.status),
          ),
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(entry.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'applied' => context.colors.primary,
      'accepted' => context.look.good,
      'rejected' => context.look.muted,
      _ => context.colors.onSurface,
    };
    return Container(
      // The whole height a finger needs.
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: 0.08), context.look.card), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(statuses[status]!, style: context.text.labelMedium!.copyWith(color: color)),
          ),
          const SizedBox(width: 4),
          Icon(Icons.expand_more_rounded, size: 20, color: color),
        ],
      ),
    );
  }
}

class _OnlyHere extends StatelessWidget {
  const _OnlyHere();

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Bu siyahı yalnız bu telefondadır. Hesabına daxil olsan, saytda da görünəcək.', style: context.text.bodyMedium),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => openAuth(context), child: const Text('Daxil ol')),
        ),
      ],
    ),
  );
}
