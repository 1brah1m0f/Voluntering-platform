import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../dates.dart';
import '../model.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.id});
  final String id;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late final AppLifecycleListener _lifecycle;

  /// The official page was opened from here: on the way back, ask how it went.
  bool _askOnReturn = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _returned);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _returned() {
    if (!_askOnReturn) return;
    _askOnReturn = false;
    final store = StoreScope.read(context);
    final status = store.saved[widget.id]?.status;
    if (status != null && status != 'saved') return;
    showMessage(
      context,
      'Müraciət etdin?',
      action: SnackBarAction(
        label: 'Bəli',
        onPressed: () => attempt(context, () async {
          if (!store.saved.containsKey(widget.id)) await store.save(widget.id);
          await store.setStatus(widget.id, 'applied');
        }),
      ),
    );
  }

  Future<void> _apply(Opportunity o) async {
    _askOnReturn = true;
    await openLink(context, o.url);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final o = store.find(widget.id);
    if (o == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: store.loading
              ? const CircularProgressIndicator()
              : const EmptyNote(icon: Icons.search_off_rounded, title: 'Fürsət tapılmadı və ya artıq mövcud deyil.'),
        ),
      );
    }
    final days = daysUntil(o.deadline, store.now);
    final margin = sideMargin(context);
    final saved = store.saved[o.id];

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Paylaş',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => SharePlus.instance.share(
              ShareParams(text: '${o.title}\nSon tarix: ${formatDate(o.deadline)}\n$siteUrl/o/${o.id}', subject: o.title),
            ),
          ),
          SaveButton(o.id, color: Colors.white),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(margin, 20, margin, 28),
        children: [
          Align(alignment: Alignment.centerLeft, child: ProgramMark(o.program, height: 34)),
          const SizedBox(height: 14),
          Text(o.title, style: context.text.headlineSmall),
          const SizedBox(height: 16),
          _Deadline(o.deadline, days),
          const SizedBox(height: 12),
          _Facts(o),
          if (saved != null) ...[
            const SizedBox(height: 12),
            _MyApplication(id: o.id, entry: saved),
          ],
          if (o.sendingOrg.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SendingOrg(o),
          ],
          if (o.description.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Haqqında', style: context.text.titleLarge),
            const SizedBox(height: 8),
            SelectableText(o.description, style: context.text.bodyLarge),
          ],
        ],
      ),
      bottomNavigationBar: Material(
        color: context.look.card,
        shape: Border(top: BorderSide(color: context.look.line)),
        child: SafeArea(
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: EdgeInsets.fromLTRB(margin, 10, margin, 0),
            child: days < 0
                ? Text('Bu fürsətə müraciət bağlanıb.', textAlign: TextAlign.center, style: context.text.bodyMedium)
                : FilledButton.icon(
                    onPressed: o.url.isEmpty ? null : () => _apply(o),
                    icon: const Icon(Icons.open_in_new_rounded, size: 20),
                    label: const Text('Rəsmi səhifədə müraciət et'),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Deadline extends StatelessWidget {
  const _Deadline(this.day, this.days);
  final DateTime day;
  final int days;

  @override
  Widget build(BuildContext context) {
    final color = context.look.deadline(days);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.1), context.look.card),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.event_rounded, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(daysLeft(days), style: context.text.titleMedium!.copyWith(color: color)),
                  Text('Son tarix ${formatDate(day)}, ${weekday(day)}', style: context.text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.o);
  final Opportunity o;

  @override
  Widget build(BuildContext context) {
    final rows = [
      (Icons.place_rounded, 'Yer', o.place),
      (Icons.date_range_rounded, 'Tarixlər', formatRange(o.startDate, o.endDate)),
      (kindLook(context, o.kind).$2, 'Növ', kinds[o.kind]!),
      (Icons.payments_rounded, 'Xərclər', costNames[o.costs]!),
      if (o.ages case (final min, final max)) (Icons.cake_rounded, 'Yaş', max == null ? 'Adətən $min+' : 'Adətən $min–$max'),
      (Icons.sell_rounded, 'Mövzular', o.interests.map((id) => topics[id] ?? id).join(', ')),
      (Icons.apartment_rounded, 'Təşkilatçı', o.organizer),
      // Next to a logo the name still helps, for example when searching for it.
      if (programLogo(o.program) != null) (Icons.flag_rounded, 'Proqram', o.program),
    ].where((row) => row.$3.isNotEmpty).toList();
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (final (i, (icon, label, value)) in rows.indexed) ...[
            if (i > 0) const Divider(indent: 34),
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 20, color: context.look.muted),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: context.text.bodySmall),
                          Text(
                            value,
                            style: context.text.titleSmall!.copyWith(color: label == 'Xərclər' && o.fullyFunded ? context.look.good : null),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Status and private note, for openings on the person's list.
class _MyApplication extends StatefulWidget {
  const _MyApplication({required this.id, required this.entry});
  final String id;
  final SavedEntry entry;

  @override
  State<_MyApplication> createState() => _MyApplicationState();
}

class _MyApplicationState extends State<_MyApplication> {
  late final _note = TextEditingController(text: widget.entry.note);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _saveNote();
    });
  }

  @override
  void didUpdateWidget(_MyApplication old) {
    super.didUpdateWidget(old);
    // Changed elsewhere, and nobody is typing here.
    if (old.entry.note != widget.entry.note && !_focus.hasFocus) _note.text = widget.entry.note;
  }

  @override
  void dispose() {
    _note.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    final text = _note.text.trim();
    if (text == widget.entry.note) return;
    await attempt(context, () => StoreScope.read(context).setNote(widget.id, text));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Going back also keeps what was typed.
    onPopInvokedWithResult: (_, _) => _saveNote(),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Müraciətin statusu', style: context.text.titleSmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final MapEntry(key: id, value: name) in statuses.entries)
                ChoiceChip(
                  label: Text(name),
                  selected: widget.entry.status == id,
                  onSelected: (_) => attempt(context, () => StoreScope.read(context).setStatus(widget.id, id)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            focusNode: _focus,
            maxLength: 1000,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: context.text.bodyMedium,
            onTapOutside: (_) => _focus.unfocus(),
            decoration: const InputDecoration(hintText: 'Qeydin: lazım olan sənədlər, suallar…', counterText: ''),
          ),
        ],
      ),
    ),
  );
}

class _SendingOrg extends StatelessWidget {
  const _SendingOrg(this.o);
  final Opportunity o;

  /// The contact is free text: an address, a phone number or a link.
  static String? _link(String contact) {
    if (contact.startsWith(RegExp('https?://'))) return contact;
    if (RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(contact)) return 'mailto:$contact';
    final digits = contact.replaceAll(RegExp(r'[\s()-]'), '');
    if (RegExp(r'^\+?\d{7,15}$').hasMatch(digits)) return 'tel:$digits';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final link = _link(o.sendingOrgContact);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Azərbaycandan göndərən təşkilat', style: context.text.bodySmall),
          const SizedBox(height: 2),
          Text(o.sendingOrg, style: context.text.titleMedium),
          const SizedBox(height: 6),
          Text('Bu proqrama birbaşa yox, bu təşkilat vasitəsilə müraciət olunur.', style: context.text.bodyMedium),
          if (o.sendingOrgContact.isNotEmpty)
            link == null
                ? Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText(o.sendingOrgContact, style: context.text.titleSmall))
                : TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => openLink(context, link),
                    child: Text(o.sendingOrgContact),
                  ),
        ],
      ),
    );
  }
}
