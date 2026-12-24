import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/filters.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'opportunity_card.dart';

/// A month at a glance: which days something closes on, and what.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _month = _monthOf(StoreScope.read(context).now);
  DateTime? _day;
  bool _mine = false;

  static DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);

  void _go(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = store.now;
    final all = store.opportunities.where((o) => !_mine || store.saved.containsKey(o.id));
    final byDay = <int, List<Opportunity>>{};
    for (final o in all) {
      if (_monthOf(o.deadline) == _month) byDay.putIfAbsent(o.deadline.day, () => []).add(o);
    }
    final next = sortByDeadline(all.where((o) => store.isOpen(o) && !o.alwaysOpen), now).firstOrNull;
    final shown = sortByDeadline(_day == null ? byDay.values.expand((l) => l) : byDay[_day!.day] ?? const [], now)
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final name = '${monthName(_month)[0].toUpperCase().replaceAll('I', 'İ')}${monthName(_month).substring(1)} ${_month.year}';

    return Scaffold(
      appBar: AppBar(title: const Text('Təqvim')),
      body: PageList(
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(liveRegion: true, child: Text(name, style: context.text.titleLarge)),
              ),
              IconButton(tooltip: 'Əvvəlki ay', onPressed: () => _go(-1), icon: const Icon(Icons.chevron_left_rounded)),
              IconButton(tooltip: 'Növbəti ay', onPressed: () => _go(1), icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
          const SizedBox(height: 8),
          Panel(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final d in const ['B.e', 'Ç.a', 'Ç', 'C.a', 'C', 'Ş', 'B'])
                        Expanded(
                          child: Text(
                            d,
                            textAlign: TextAlign.center,
                            style: context.text.labelSmall!.copyWith(color: context.look.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                for (var first = 2 - _month.weekday; first <= days; first += 7)
                  Row(
                    children: [
                      for (var d = first; d < first + 7; d++)
                        Expanded(
                          child: d < 1 || d > days
                              ? const SizedBox.shrink()
                              : _Day(
                                  day: DateTime(_month.year, _month.month, d),
                                  items: byDay[d] ?? const [],
                                  today: daysUntil(DateTime(_month.year, _month.month, d), now) == 0,
                                  chosen: _day?.day == d,
                                  onTap: () => setState(() => _day = _day?.day == d ? null : DateTime(_month.year, _month.month, d)),
                                ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              if (store.saved.isNotEmpty)
                FilterChip(label: const Text('Yalnız saxladıqlarım'), selected: _mine, onSelected: (on) => setState(() => _mine = on)),
              if (next != null && _monthOf(next.deadline) != _month)
                ActionChip(
                  label: Text('Növbəti: ${next.deadline.day} ${monthName(next.deadline)}'),
                  onPressed: () => setState(() {
                    _month = _monthOf(next.deadline);
                    _day = null;
                  }),
                ),
            ],
          ),
          Heading(_day == null ? 'Bu ay' : '${_day!.day} ${monthName(_day!)}, ${weekday(_day!)}', top: 14),
          if (shown.isEmpty) Text('Son tarixi olan fürsət yoxdur.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          for (final o in shown) Padding(key: ValueKey(o.id), padding: const EdgeInsets.only(bottom: 12), child: OpportunityCard(o)),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.items, required this.today, required this.chosen, required this.onTap});
  final DateTime day;
  final List<Opportunity> items;
  final bool today;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = items.any((o) => store.saved.containsKey(o.id));
    final color = chosen ? context.colors.onPrimary : null;
    return Semantics(
      button: items.isNotEmpty,
      selected: chosen,
      label: '${day.day} ${monthName(day)}${items.isEmpty ? '' : ', ${items.length} fürsət'}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: items.isEmpty ? null : onTap,
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: chosen ? context.colors.primary : null,
            borderRadius: BorderRadius.circular(12),
            border: today ? Border.all(color: context.colors.primary, width: 1.5) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                maxLines: 1,
                softWrap: false,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                style: context.text.bodyMedium!.copyWith(
                  height: 1.2,
                  color: color ?? (items.isEmpty ? context.look.muted : null),
                  fontWeight: items.isEmpty ? FontWeight.w400 : FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              // Up to three dots; yellow means one of them is on the person's list.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < items.length.clamp(0, 3); i++)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: mine && i == 0 ? sun : color ?? context.colors.primary),
                    ),
                  if (items.isEmpty) const SizedBox(height: 6),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
