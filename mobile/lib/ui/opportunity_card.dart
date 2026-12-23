import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'detail_page.dart';

/// One opening with what decides whether to open it: what, where, until when and who pays.
class OpportunityCard extends StatelessWidget {
  const OpportunityCard(this.item, {super.key, this.showFit = false, this.footer});
  final Opportunity item;

  /// Says why it suits the person, when it does.
  final bool showFit;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final days = daysUntil(item.deadline, store.now);
    final match = showFit ? store.matches[item.id] : null;
    final (kindColor, kindIcon) = kindLook(context, item.kind);
    final fresh = days >= 0 && store.now.difference(item.createdAt) < const Duration(days: 4);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 14),
      onTap: () => openPage<void>(context, DetailPage(id: item.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: ProgramMark(item.program, height: 22)),
              ),
              if (fresh)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: sun, borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    'Yeni',
                    style: context.text.labelSmall!.copyWith(color: const Color(0xFF1A1A1A), fontWeight: FontWeight.w600),
                  ),
                ),
              SaveButton(item.id),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10, top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium!.copyWith(color: days < 0 ? context.look.muted : null),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    if (item.place.isNotEmpty) IconLine(item.isOnline ? Icons.wifi_rounded : Icons.place_rounded, item.place),
                    if (item.kind != 'online') IconLine(kindIcon, kinds[item.kind]!, color: kindColor),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    DeadlineTag(item.deadline, days),
                    if (item.fullyFunded) Tag('Xərclər qarşılanır', icon: Icons.check_rounded, color: context.look.good),
                  ],
                ),
                if (match != null && match.score >= goodMatch && match.reasons.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Sənə uyğundur (${match.reasons.take(2).join(', ')})', style: context.text.labelMedium!.copyWith(color: context.colors.primary)),
                ],
                ?footer,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Short text on a light shade of its colour.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.icon, this.color});
  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.look.muted;
    return Container(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 8, 5, 10, 5),
      decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: 0.09), context.look.card), borderRadius: BorderRadius.circular(9)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 5)],
          Flexible(
            child: Text(label, style: context.text.labelMedium!.copyWith(fontSize: 13, color: color)),
          ),
        ],
      ),
    );
  }
}

/// "31 dekabr, 8 gün qalıb"
class DeadlineTag extends StatelessWidget {
  const DeadlineTag(this.day, this.days, {super.key});
  final DateTime day;
  final int days;

  @override
  Widget build(BuildContext context) =>
      Tag('${day.day} ${monthName(day)}, ${daysLeft(days).toLowerCase()}', icon: Icons.schedule_rounded, color: context.look.deadline(days));
}

/// The short form, for lists inside other pages.
class OpportunityRow extends StatelessWidget {
  const OpportunityRow(this.item, {super.key, this.showDay = true});
  final Opportunity item;

  /// Not needed where the day is already said.
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final days = daysUntil(item.deadline, StoreScope.of(context).now);
    final (kindColor, kindIcon) = kindLook(context, item.kind);
    final color = showDay ? context.look.deadline(days) : kindColor;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      onTap: () => openPage<void>(context, DetailPage(id: item.id)),
      child: Row(
        children: [
          Semantics(
            label: showDay ? '${formatDate(item.deadline)}, ${daysLeft(days)}' : kinds[item.kind],
            excludeSemantics: true,
            child: Container(
              width: 48,
              height: 52,
              decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: 0.1), context.look.card), borderRadius: BorderRadius.circular(12)),
              child: MediaQuery.withNoTextScaling(
                child: showDay
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('${item.deadline.day}', style: context.text.titleLarge!.copyWith(height: 1.1, color: color)),
                          Text(monthName(item.deadline).substring(0, 3), style: context.text.labelSmall!.copyWith(color: color)),
                        ],
                      )
                    : Icon(kindIcon, color: color),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                const SizedBox(height: 2),
                Text(
                  [if (item.place.isNotEmpty) item.place, if (item.fullyFunded) 'xərclər qarşılanır'].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          SaveButton(item.id),
        ],
      ),
    );
  }
}
