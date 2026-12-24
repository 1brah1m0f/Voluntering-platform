import 'package:material_ui/material_ui.dart';

import '../data/details.dart';
import '../theme.dart';
import 'common.dart';

/// The text of an opening or a programme: what it is, the minimum requirements in a card, then its
/// other lists.
class ListingText extends StatelessWidget {
  const ListingText(this.details, {super.key});
  final Details details;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (details.intro.isNotEmpty) ...[const Heading('Haqqında'), _Intro(details.intro)],
      for (final part in details.parts)
        if (part.title == Details.requirementsTitle)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(part.title, style: context.text.titleLarge)),
                  for (final item in part.items) _Point(item, mark: Icon(Icons.check_circle_rounded, size: 22, color: context.look.good)),
                ],
              ),
            ),
          )
        else ...[
          Heading(part.title, top: 26),
          for (final (i, item) in part.items.indexed)
            _Point(
              item,
              first: i == 0,
              mark: part.numbered
                  ? Text('${i + 1}.', style: context.text.titleSmall!.copyWith(color: context.colors.primary))
                  : Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(Icons.circle, size: 6, color: context.look.muted),
                    ),
            ),
        ],
      if (details.note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Text(details.note, style: context.text.bodySmall),
        ),
    ],
  );
}

class _Point extends StatelessWidget {
  const _Point(this.text, {required this.mark, this.first = false});
  final String text;
  final Widget mark;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 24, child: mark),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: context.text.bodyMedium)),
      ],
    ),
  );
}

/// The first lines, and the rest when asked for.
class _Intro extends StatefulWidget {
  const _Intro(this.text);
  final String text;

  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  static const _short = 420;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > _short * 1.3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(!long || _all ? widget.text : '${widget.text.substring(0, widget.text.lastIndexOf(' ', _short))}…', style: context.text.bodyLarge),
        if (long && !_all) TextButton(style: flatButton, onPressed: () => setState(() => _all = true), child: const Text('Davamını oxu')),
      ],
    );
  }
}
