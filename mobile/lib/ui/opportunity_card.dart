import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'detail_page.dart';

class OpportunityCard extends StatelessWidget {
  const OpportunityCard(this.item, {super.key, this.showDeadline = false, this.showFit = false, this.footer});
  final Opportunity item;

  /// Outside the timeline the card names its own deadline.
  final bool showDeadline;

  /// Says why it suits the person, when it does.
  final bool showFit;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final days = daysUntil(item.deadline, StoreScope.of(context).now);
    final match = showFit ? StoreScope.of(context).matches[item.id] : null;
    final (kindColor, kindIcon) = kindLook(context, item.kind);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 16),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DetailPage(id: item.id))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: ProgramMark(item.program)),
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
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    if (showDeadline)
                      IconLine(
                        Icons.event_rounded,
                        days < 0
                            ? 'Bağlanıb, ${formatDate(item.deadline)}'
                            : '${item.deadline.day} ${monthName(item.deadline)}, ${daysLeft(days).toLowerCase()}',
                        color: context.look.deadline(days),
                      ),
                    if (item.place.isNotEmpty) IconLine(item.isOnline ? Icons.wifi_rounded : Icons.place_rounded, item.place),
                    if (item.kind != 'online') IconLine(kindIcon, kinds[item.kind]!, color: kindColor),
                    if (item.fullyFunded) IconLine(Icons.check_circle_rounded, 'Xərclər tam qarşılanır', color: context.look.good),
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
