import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/backend.dart';
import '../data/model.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';

/// Side margin that keeps the content readable on tablets and in landscape.
double sideMargin(BuildContext context, {double width = 720}) => max(16, (MediaQuery.sizeOf(context).width - width) / 2);

/// For text buttons that start where the text above them starts.
final flatButton = TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft);

void showMessage(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
}

/// Runs [task] and shows its error, if it has one.
Future<bool> attempt(BuildContext context, Future<void> Function() task) async {
  try {
    await task();
    return true;
  } on AppError catch (e) {
    if (context.mounted) showMessage(context, e.message);
    return false;
  }
}

/// Opens a page, an e-mail address or a phone number in the app made for it.
Future<void> openLink(BuildContext context, String link) async {
  final uri = Uri.tryParse(link);
  // The links are typed by people, so anything but these is not opened.
  final safe = uri != null && const {'https', 'http', 'mailto', 'tel'}.contains(uri.scheme);
  var opened = false;
  if (safe) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
  }
  if (!opened && context.mounted) showMessage(context, 'Link açılmadı: $link');
}

/// Official logo of the programme on white, or its name when there is no logo.
class ProgramMark extends StatelessWidget {
  const ProgramMark(this.program, {super.key, this.height = 24});
  final String program;
  final double height;

  @override
  Widget build(BuildContext context) {
    final logo = programLogo(program);
    if (logo == null) {
      return Text(
        program,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.labelMedium!.copyWith(color: context.look.muted),
      );
    }
    final image = Image.asset(logo, height: height, fit: BoxFit.contain, alignment: Alignment.centerLeft, semanticLabel: program);
    // Most logos are drawn for a white background.
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: height * 5.5),
      child: dark
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
              child: image,
            )
          : image,
    );
  }
}

/// Small icon with a text next to it.
class IconLine extends StatelessWidget {
  const IconLine(this.icon, this.label, {super.key, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.look.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label, style: context.text.bodySmall!.copyWith(color: color)),
        ),
      ],
    );
  }
}

/// Adds to the list or takes from it.
class SaveButton extends StatelessWidget {
  const SaveButton(this.id, {super.key, this.color});
  final String id;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final saved = StoreScope.of(context).saved.containsKey(id);
    return IconButton(
      tooltip: saved ? 'Siyahıdan çıxar' : 'Siyahıma əlavə et',
      isSelected: saved,
      onPressed: () {
        HapticFeedback.lightImpact();
        saved ? removeFromList(context, id) : saveToList(context, id);
      },
      icon: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
        child: Icon(
          saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          key: ValueKey(saved),
          color: color ?? (saved ? context.colors.primary : context.look.muted),
        ),
      ),
    );
  }
}

/// Adds to the list. The first time, asks to allow reminders.
Future<void> saveToList(BuildContext context, String id) async {
  final store = StoreScope.read(context);
  if (!await attempt(context, () => store.save(id))) return;
  if (store.remindersOn && !store.remindersAsked) {
    final allowed = await store.askForReminders();
    if (context.mounted && allowed) showMessage(context, 'Bağlanmasına 7, 3 və 1 gün qalanda xatırladacağıq.');
  }
}

/// Removes at once; "Geri qaytar" brings it back with its status and note.
Future<void> removeFromList(BuildContext context, String id) async {
  final store = StoreScope.read(context);
  final before = store.saved[id];
  if (before == null || !await attempt(context, () => store.unsave(id)) || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  showMessage(
    context,
    'Siyahından çıxarıldı',
    action: SnackBarAction(
      label: 'Geri qaytar',
      onPressed: () async {
        try {
          await store.change(Change.insert(Section.saved, id, {'status': before.status, 'note': before.note, 'checklist': before.checklist}));
        } on AppError catch (e) {
          messenger.showSnackBar(SnackBar(content: Text(e.message)));
        }
      },
    ),
  );
}

/// What a page says when it has nothing to show.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.icon, required this.title, this.text, this.button, this.onPressed});
  final IconData icon;
  final String title;
  final String? text;
  final String? button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 44, color: context.look.muted),
        const SizedBox(height: 16),
        Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
        if (text != null) ...[
          const SizedBox(height: 6),
          Text(
            text!,
            style: context.text.bodyMedium!.copyWith(color: context.look.muted),
            textAlign: TextAlign.center,
          ),
        ],
        if (button != null) ...[const SizedBox(height: 20), FilledButton(onPressed: onPressed, child: Text(button!))],
      ],
    ),
  );
}

/// White block with a thin line around it.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.look.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.look.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// The scrolling body of most pages, with side margins for every width.
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.width = 720, this.onRefresh, this.controller});
  final List<Widget> children;
  final double width;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final margin = sideMargin(context, width: width);
    final list = ListView(
      controller: controller,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(margin, 18, margin, 28 + MediaQuery.paddingOf(context).bottom),
      children: children,
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

/// Cards side by side that go on past the edge of the screen, all as tall as the tallest.
class Strip extends StatelessWidget {
  const Strip({super.key, required this.children, this.gap = 12});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) SizedBox(width: gap), child],
        ],
      ),
    ),
  );
}

/// Heading of a part of a page, with an optional link at the other end.
class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.link, this.onLink, this.top = 32});
  final String title;
  final String? link;
  final VoidCallback? onLink;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    // The link brings its own height.
    padding: EdgeInsets.only(top: link == null ? top : max(0, top - 12), bottom: link == null ? 12 : 0),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Semantics(header: true, child: Text(title, style: context.text.titleLarge)),
        ),
        if (link != null)
          TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.only(left: 12), minimumSize: const Size(48, 48)),
            onPressed: onLink,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(link!, style: context.text.labelMedium!.copyWith(color: context.colors.primary)),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Coloured box for something to notice.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.color, this.icon = Icons.info_outline_rounded, this.button, this.onPressed});
  final String text;
  final Color? color;
  final IconData icon;
  final String? button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: 0.09), context.look.card), borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 12, 14, button == null ? 12 : 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: context.text.bodyMedium),
                  if (button != null) TextButton(style: flatButton, onPressed: onPressed, child: Text(button!)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows of links in one block.
class LinkPanel extends StatelessWidget {
  const LinkPanel(this.rows, {super.key});
  final List<LinkRow> rows;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(indent: 56), row],
      ],
    ),
  );
}

class LinkRow extends StatelessWidget {
  const LinkRow({super.key, required this.icon, required this.title, this.subtitle, required this.onTap, this.outside = false, this.color});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Opens the browser.
  final bool outside;
  final Color? color;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.fromLTRB(16, 2, 14, 2),
    horizontalTitleGap: 14,
    minLeadingWidth: 24,
    leading: Icon(icon, color: color ?? context.colors.primary),
    title: Text(title, style: context.text.titleSmall!.copyWith(color: color)),
    subtitle: subtitle == null ? null : Text(subtitle!, style: context.text.bodySmall),
    trailing: Icon(outside ? Icons.open_in_new_rounded : Icons.chevron_right_rounded, size: 20, color: context.look.muted),
    onTap: onTap,
  );
}

Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => page));

/// Asks before something that can't be taken back.
Future<bool> confirm(BuildContext context, String question, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question, style: context.text.bodyLarge),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ləğv et')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// One of several values, chosen from a list that opens from below.
class PickField extends StatelessWidget {
  const PickField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.none = 'Seçilməyib',
    this.canClear = true,
  });
  final String label;

  /// Names by value.
  final Map<String, String> options;
  final String? value;

  /// Gets null when [none] is chosen.
  final ValueChanged<String?> onChanged;
  final String none;
  final bool canClear;

  @override
  Widget build(BuildContext context) {
    final name = options[value];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: context.text.titleSmall)),
        const SizedBox(height: 6),
        Semantics(
          button: true,
          label: '$label: ${name ?? none}',
          excludeSemantics: true,
          child: Material(
            color: context.look.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: context.colors.outline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _choose(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(name ?? none, style: context.text.bodyMedium!.copyWith(color: name == null ? context.look.muted : null)),
                    ),
                    Icon(Icons.expand_more_rounded, color: context.look.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _choose(BuildContext context) async {
    FocusScope.of(context).unfocus();
    // Wrapped, because closing the sheet also gives null.
    final chosen = await showModalBottomSheet<(String?,)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.only(bottom: 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(label, style: context.text.titleLarge),
          ),
          if (canClear) _option(context, none, value == null, null),
          for (final MapEntry(key: id, value: name) in options.entries) _option(context, name, id == value, id),
        ],
      ),
    );
    if (chosen != null) onChanged(chosen.$1);
  }

  Widget _option(BuildContext context, String name, bool chosen, String? id) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    selected: chosen,
    title: Text(name, style: context.text.bodyLarge!.copyWith(fontWeight: chosen ? FontWeight.w600 : null)),
    trailing: chosen ? Icon(Icons.check_rounded, color: context.colors.primary) : null,
    onTap: () => Navigator.pop(context, (id,)),
  );
}

/// A field with its name above it.
class Labelled extends StatelessWidget {
  const Labelled(this.label, this.field, {super.key, this.hint});
  final String label;
  final Widget field;
  final String? hint;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.titleSmall),
        const SizedBox(height: 6),
        field,
        if (hint != null) ...[const SizedBox(height: 6), Text(hint!, style: context.text.bodySmall)],
      ],
    ),
  );
}

/// Shows what was loaded last time at once and replaces it with the server's answer.
class Kept extends StatefulWidget {
  const Kept({super.key, required this.name, required this.load, required this.builder});

  /// Where the answer is kept on the phone.
  final String name;

  /// Has to give plain JSON.
  final Future<Object?> Function() load;

  /// The data is null until there is something to show.
  final Widget Function(BuildContext context, Object? data, String? error, Future<void> Function() reload) builder;

  @override
  State<Kept> createState() => _KeptState();
}

class _KeptState extends State<Kept> {
  late Object? _data = StoreScope.read(context).kept(widget.name);
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = StoreScope.read(context);
    try {
      final data = await widget.load();
      store.keep(widget.name, data);
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on AppError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _data, _error, _load);
}

/// Round photo, or the first letters of the name.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.url, required this.name, this.size = 48});
  final String url;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letters = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w.characters.first.toUpperCase()).join();
    final initials = ColoredBox(
      color: context.colors.secondaryContainer,
      child: Center(
        child: letters.isEmpty
            ? Icon(Icons.person_rounded, size: size * 0.55, color: context.colors.onSecondaryContainer)
            : Text(
                letters,
                textScaler: TextScaler.noScaling,
                style: context.text.titleMedium!.copyWith(fontSize: size * 0.36, color: context.colors.onSecondaryContainer),
              ),
      ),
    );
    return ExcludeSemantics(
      child: ClipOval(
        child: SizedBox.square(
          dimension: size,
          child: url.startsWith('https://') ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => initials) : initials,
        ),
      ),
    );
  }
}

/// Asks for one line of text; null when closed or left empty.
Future<String?> askText(BuildContext context, {required String title, required String label, String text = '', required String action, int max = 100}) async {
  final answer = await showDialog<String>(context: context, builder: (_) => _TextDialog(title, label, text, action, max));
  return (answer ?? '').trim().isEmpty ? null : answer!.trim();
}

class _TextDialog extends StatefulWidget {
  const _TextDialog(this.title, this.label, this.text, this.action, this.max);
  final String title;
  final String label;
  final String text;
  final String action;
  final int max;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.text.length > widget.max ? widget.text.substring(0, widget.max) : widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title, style: context.text.titleLarge),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: widget.max,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: widget.label, counterText: ''),
      onSubmitted: (text) => Navigator.pop(context, text),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ləğv et')),
      TextButton(onPressed: () => Navigator.pop(context, _text.text), child: Text(widget.action)),
    ],
  );
}

/// Said while changes wait for the internet.
class WaitingNote extends StatelessWidget {
  const WaitingNote({super.key});

  @override
  Widget build(BuildContext context) => Notice(
    '${StoreScope.of(context).waiting} dəyişiklik telefonda saxlanılıb. İnternet gələndə göndəriləcək.',
    icon: Icons.cloud_upload_outlined,
    color: context.look.soon,
  );
}
