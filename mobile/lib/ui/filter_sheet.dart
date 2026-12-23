import 'package:material_ui/material_ui.dart';

import '../data/filters.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';

/// All filters. Returns the chosen ones, or null when the sheet is swiped away.
Future<Filters?> showFilterSheet(BuildContext context, Filters current) => showModalBottomSheet<Filters>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (_) => _FilterSheet(current),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet(this.current);
  final Filters current;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Filters _f = widget.current;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    // Offers only what the list has, so no choice leads to an empty page by itself.
    final pool = Filters(closed: _f.closed).apply(store.opportunities, store.now);
    List<String> values(Iterable<String> Function(Opportunity) read) => {for (final o in pool) ...read(o)}.where((v) => v.isNotEmpty).toList();
    final presentKinds = values((o) => [o.kind]);
    final presentTopics = values((o) => o.interests);
    final countries = values((o) => [if (!o.isOnline) o.country])..sort((a, b) => plain(a).compareTo(plain(b)));
    final programs = values((o) => [o.program])..sort((a, b) => plain(a).compareTo(plain(b)));
    final count = _f.apply(store.opportunities, store.now).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            children: [
              Text('Filtrlər', style: context.text.titleLarge),
              _group(
                'Növ',
                {
                  for (final k in kinds.entries)
                    if (presentKinds.contains(k.key) || _f.kind == k.key) k.key: k.value,
                },
                _f.kind,
                (v) => _f.copyWith(kind: () => v),
              ),
              _group(
                'Ölkə',
                {for (final c in countries) c: c, if (_f.country != null) _f.country!: _f.country!},
                _f.country,
                (v) => _f.copyWith(country: () => v),
              ),
              _group(
                'Mövzu',
                {
                  for (final t in topics.entries)
                    if (presentTopics.contains(t.key) || _f.topic == t.key) t.key: t.value,
                },
                _f.topic,
                (v) => _f.copyWith(topic: () => v),
              ),
              _group(
                'Proqram',
                {for (final p in programs) p: p, if (_f.program != null) _f.program!: _f.program!},
                _f.program,
                (v) => _f.copyWith(program: () => v),
              ),
              const SizedBox(height: 12),
              _toggle('Xərclər tam qarşılanır', _f.funded, (on) => _f.copyWith(funded: on)),
              _toggle('7 gün içində bağlanır', _f.soon, (on) => _f.copyWith(soon: on)),
              _toggle('Onlayn', _f.online, (on) => _f.copyWith(online: on)),
              _toggle('Bağlananları da göstər', _f.closed, (on) => _f.copyWith(closed: on)),
            ],
          ),
        ),
        Divider(color: context.look.line),
        Padding(
          padding: EdgeInsets.fromLTRB(12, 10, 20, 10 + MediaQuery.paddingOf(context).bottom),
          child: Row(
            children: [
              TextButton(
                onPressed: _f.count == 0 ? null : () => setState(() => _f = Filters(query: _f.query)),
                child: const Text('Təmizlə'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(onPressed: () => Navigator.pop(context, _f), child: Text(count == 0 ? 'Nəticə yoxdur' : '$count nəticəyə bax')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _group(String title, Map<String, String> options, String? chosen, Filters Function(String?) change) {
    if (options.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.titleSmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final MapEntry(key: id, value: name) in options.entries)
                ChoiceChip(label: Text(name), selected: chosen == id, onSelected: (on) => setState(() => _f = change(on ? id : null))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toggle(String label, bool on, Filters Function(bool) change) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: context.text.bodyMedium),
    value: on,
    onChanged: (v) => setState(() => _f = change(v)),
  );
}
