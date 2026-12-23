import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../backend.dart';
import '../model.dart';
import '../store.dart';
import '../theme.dart';

/// Side margin that keeps the content readable on tablets and in landscape.
double sideMargin(BuildContext context, {double width = 720}) => max(16, (MediaQuery.sizeOf(context).width - width) / 2);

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
      return Text(program, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium!.copyWith(color: context.look.muted));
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
        Flexible(child: Text(label, style: context.text.bodySmall!.copyWith(color: color))),
      ],
    );
  }
}

/// Adds to the list or takes from it. The first time, asks to allow reminders.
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
      onPressed: () => saved ? removeFromList(context, id) : _save(context),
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

  Future<void> _save(BuildContext context) async {
    final store = StoreScope.read(context);
    if (!await attempt(context, () => store.save(id))) return;
    if (store.remindersOn && !store.remindersAsked) {
      final allowed = await store.askForReminders();
      if (context.mounted && allowed) showMessage(context, 'Bağlanmasına 7, 3 və 1 gün qalanda xatırladacağıq.');
    }
  }
}

/// Removes at once; "Geri qaytar" brings it back with its status and note.
Future<void> removeFromList(BuildContext context, String id) async {
  final store = StoreScope.read(context);
  final before = store.saved[id];
  if (before == null || !await attempt(context, () => store.remove(id)) || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  showMessage(
    context,
    'Siyahından çıxarıldı',
    action: SnackBarAction(
      label: 'Geri qaytar',
      onPressed: () async {
        try {
          await store.save(id);
          if (before.status != 'saved') await store.setStatus(id, before.status);
          if (before.note.isNotEmpty) await store.setNote(id, before.note);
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
          Text(text!, style: context.text.bodyMedium!.copyWith(color: context.look.muted), textAlign: TextAlign.center),
        ],
        if (button != null) ...[
          const SizedBox(height: 20),
          FilledButton(onPressed: onPressed, child: Text(button!)),
        ],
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
