import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'detail_page.dart';

/// One opening, the same everywhere: whose it is, what, where and when, and who pays. Each detail
/// keeps its place, so a list can be read down at a glance.
class OpeningRow extends StatelessWidget {
  const OpeningRow(this.item, {super.key, this.showDeadline = true, this.showFit = false, this.footer});
  final Opportunity item;

  /// Not needed where the day is already said above.
  final bool showDeadline;

  /// Says why it suits the person, when it does.
  final bool showFit;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final days = daysUntil(item.deadline, store.now);
    final match = showFit ? store.matches[item.id] : null;
    final (_, kindIcon) = kindLook(context, item.kind);
    final trip = formatRange(item.startDate, item.endDate);
    final fresh = days >= 0 && store.now.difference(item.createdAt) < const Duration(days: 4);
    return InkWell(
      onTap: () => openPage<void>(context, DetailPage(id: item.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: ProgramMark(item.program, height: 20)),
                ),
                if (fresh) Text('Yeni', style: context.text.labelMedium!.copyWith(color: context.colors.primary)),
                SaveButton(item.id),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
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
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      if (item.place.isNotEmpty) IconLine(item.isOnline ? Icons.wifi_rounded : Icons.place_outlined, item.place),
                      if (trip.isNotEmpty) IconLine(Icons.date_range_outlined, trip),
                      if (!const {'online', 'other'}.contains(item.kind)) IconLine(kindIcon, kinds[item.kind]!),
                      if (item.fullyFunded) IconLine(Icons.check_circle_rounded, 'Xərclər qarşılanır', color: context.look.good),
                    ],
                  ),
                  if (showDeadline) ...[const SizedBox(height: 12), DeadlineTag(item.deadline, days)],
                  if (match != null && match.score >= goodMatch && match.reasons.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Sənə uyğundur: ${match.reasons.take(2).join(', ')}', style: context.text.labelMedium!.copyWith(color: context.colors.primary)),
                  ],
                  ?footer,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An opening alone in its card.
class OpportunityCard extends StatelessWidget {
  const OpportunityCard(this.item, {super.key, this.showFit = false, this.footer});
  final Opportunity item;
  final bool showFit;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: OpeningRow(item, showFit: showFit, footer: footer),
  );
}

/// Openings that belong together, in one card.
class OpeningGroup extends StatelessWidget {
  const OpeningGroup(this.items, {super.key, this.showDeadline = true, this.wrap});
  final List<Opportunity> items;
  final bool showDeadline;

  /// Puts something around each row.
  final Widget Function(Opportunity item, Widget row)? wrap;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, o) in items.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          KeyedSubtree(
            key: ValueKey(o.id),
            child: wrap?.call(o, OpeningRow(o, showDeadline: showDeadline)) ?? OpeningRow(o, showDeadline: showDeadline),
          ),
        ],
      ],
    ),
  );
}

/// Short text on a light shade of its colour.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.icon, this.color, this.fill});
  final String label;
  final IconData? icon;
  final Color? color;

  /// Instead of the light shade.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.look.muted;
    return Container(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 8, 5, 10, 5),
      decoration: BoxDecoration(color: fill ?? Color.alphaBlend(color.withValues(alpha: 0.09), context.look.card), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 5)],
          Flexible(
            child: Text(label, style: context.text.labelMedium!.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

/// How long is left. Yellow means a week or less, and nothing else in the app is marked so. Green: there is no deadline.
class DeadlineTag extends StatelessWidget {
  const DeadlineTag(this.day, this.days, {super.key, this.short = false});
  final DateTime day;
  final int days;

  /// Only "3 gün qalıb", next to the date itself.
  final bool short;

  @override
  Widget build(BuildContext context) {
    if (days > 9999) return Tag(daysLeft(days), icon: Icons.event_available_rounded, color: context.look.good);
    final label = short ? daysLeft(days) : '${day.day} ${monthName(day)}, ${daysLeft(days).toLowerCase()}';
    return days >= 0 && days <= 7
        ? Tag(label, icon: Icons.schedule_rounded, color: const Color(0xFF1A1A1A), fill: sun)
        : Tag(label, icon: Icons.schedule_rounded);
  }
}
