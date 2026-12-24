import 'package:material_ui/material_ui.dart';

import '../data/config.dart';
import '../data/content.dart';
import '../data/dates.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'ai_pages.dart';
import 'chat_page.dart';
import 'common.dart';
import 'documents_page.dart';
import 'learn_pages.dart';
import 'opportunity_card.dart';
import 'profile_page.dart';
import 'questions.dart';
import 'story.dart';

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
    final program = Content.all.program(o.program);
    final similar = _similar(store, o);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(tooltip: 'Paylaş', icon: const Icon(Icons.share_rounded), onPressed: () => shareOpening(context, o)),
          SaveButton(o.id, color: Colors.white),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(margin, 20, margin, 28),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: program == null
                ? ProgramMark(o.program, height: 34)
                : InkWell(
                    onTap: () => openPage<void>(context, ProgramPage(program)),
                    child: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: ProgramMark(o.program, height: 34)),
                  ),
          ),
          const SizedBox(height: 14),
          Text(o.title, style: context.text.headlineSmall),
          const SizedBox(height: 16),
          _KeyFacts(o, days),
          if (saved != null) ...[const SizedBox(height: 12), _MyApplication(key: ValueKey(o.id), item: o, entry: saved)],
          const SizedBox(height: 12),
          _Facts(o),
          _AgeHint(o),
          if (saved?.status == 'accepted') ...[const SizedBox(height: 12), _Peers(o.id, sharing: saved!.shareContact)],
          if (o.sendingOrg.isNotEmpty) ...[const SizedBox(height: 12), _SendingOrg(o)],
          if (o.description.isNotEmpty) ...[const Heading('Haqqında'), _Description(o.description)],
          const Heading('Müraciətə hazırlaş'),
          LinkPanel([
            LinkRow(
              icon: Icons.auto_awesome_rounded,
              title: 'Bu fürsət haqqında soruş',
              subtitle: 'Şərtlər, xərclər, son tarix',
              onTap: () => openPage<void>(context, ChatPage(about: o)),
            ),
            LinkRow(
              icon: Icons.edit_note_rounded,
              title: 'Motivasiya məktubu',
              subtitle: store.letter(o.id) == null ? 'Özün yaz və ya AI ilə hazırla' : 'Yadda saxlanılıb: ${formatMoment(store.letter(o.id)!.updatedAt)}',
              onTap: () => openPage<void>(context, LetterPage(o)),
            ),
            LinkRow(
              icon: Icons.folder_rounded,
              title: 'Sənədləri götür',
              subtitle: store.shelf.all.isEmpty ? 'CV, pasport, sertifikat: bir dəfə qoy, hər müraciətdə götür' : '${store.shelf.all.length} sənəd hazırdır',
              onTap: () => openPage<void>(context, DocumentsPage(about: o)),
            ),
            LinkRow(
              icon: Icons.fact_check_rounded,
              title: 'Müraciəti yoxlat',
              subtitle: 'AI məktubunu və ya CV-ni elana görə qiymətləndirir',
              onTap: () => openPage<void>(context, ReviewPage(o)),
            ),
            if (days >= 0)
              LinkRow(icon: Icons.edit_calendar_rounded, title: 'Son tarixi təqvimə əlavə et', outside: true, onTap: () => openLink(context, _calendarLink(o))),
          ]),
          const Heading('Faydalı oxu'),
          GuideLinks(kind: o.kind),
          Questions(scope: 'opportunity:${o.id}'),
          if (similar.isNotEmpty) ...[
            const Heading('Oxşar fürsətlər'),
            for (final other in similar) Padding(key: ValueKey(other.id), padding: const EdgeInsets.only(bottom: 12), child: OpportunityCard(other)),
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

/// Up to three other open ones on the same topics, or of the same kind or programme.
List<Opportunity> _similar(Store store, Opportunity current) {
  final scores = <Opportunity, int>{
    for (final o in store.opportunities)
      if (o.id != current.id && store.isOpen(o))
        o: 2 * o.interests.where(current.interests.contains).length + (o.kind == current.kind ? 1 : 0) + (o.program == current.program ? 1 : 0),
  }..removeWhere((_, score) => score == 0);
  final list = scores.keys.toList()..sort((a, b) => scores[a] != scores[b] ? scores[b]! - scores[a]! : a.deadline.compareTo(b.deadline));
  return list.take(3).toList();
}

/// An all-day event on the last day, in the person's calendar app or Google Calendar.
String _calendarLink(Opportunity o) {
  String day(DateTime d) => '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';
  final next = DateTime(o.deadline.year, o.deadline.month, o.deadline.day + 1);
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': 'Son tarix: ${o.title}',
    'dates': '${day(o.deadline)}/${day(next)}',
    'details': '${o.title}\n$siteUrl/o/${o.id}\n${o.url}',
  }).toString();
}

/// Said when the person's age doesn't fit the usual limits, or isn't known.
class _AgeHint extends StatelessWidget {
  const _AgeHint(this.o);
  final Opportunity o;

  @override
  Widget build(BuildContext context) {
    final profile = StoreScope.of(context).profile;
    final range = o.ages;
    if (profile == null || range == null) return const SizedBox.shrink();
    final fit = ageFit(o, profile.birthYear);
    if (fit == AgeFit.ok) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: fit == null
          ? Notice(
              'Doğum ilini yaz, yaşına uyğun olub-olmadığını yoxlayaq.',
              icon: Icons.cake_outlined,
              button: 'Profili aç',
              onPressed: () => openPage<void>(context, const ProfilePage()),
            )
          : Notice(
              'Bu növ proqramlar adətən ${range.$2 == null ? '${range.$1}+' : '${range.$1}–${range.$2}'} yaş üçündür. Şərtləri rəsmi səhifədə yoxla.',
              icon: Icons.warning_amber_rounded,
              color: context.look.soon,
            ),
    );
  }
}

/// Others accepted to the same programme, for people who share their own contact too.
class _Peers extends StatelessWidget {
  const _Peers(this.id, {required this.sharing});
  final String id;
  final bool sharing;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Qəbul olunan digər iştirakçılar', style: context.text.titleSmall),
          const SizedBox(height: 4),
          Text('Əlaqələr hər iki tərəfin qəbulu təsdiqlənəndən sonra görünür.', style: context.text.bodySmall),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Adımı və e-poçtumu bu proqrama qəbul olunan digərləri ilə paylaş', style: context.text.bodyMedium),
            value: sharing,
            onChanged: store.signedIn ? (on) => attempt(context, () => store.change(Change.update(Section.saved, id, {'share_contact': on}))) : null,
          ),
          if (sharing && store.signedIn)
            Kept(
              name: 'peers/$id',
              load: () => store.backend.peers(id),
              builder: (context, data, error, _) {
                final people = (data as List?)?.cast<Map<String, dynamic>>();
                if (people == null) return Text(error ?? 'Yüklənir…', style: context.text.bodySmall);
                if (people.isEmpty) return Text('Hələ ki əlaqəsini paylaşan başqa iştirakçı yoxdur.', style: context.text.bodySmall);
                return Column(
                  children: [
                    for (final p in people)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Avatar(url: '${p['avatar_url'] ?? ''}', name: '${p['full_name'] ?? ''}', size: 40),
                        title: Text('${p['full_name']}'.isEmpty ? '${p['email']}' : '${p['full_name']}', style: context.text.titleSmall),
                        subtitle: Text('${p['email']}', style: context.text.bodySmall),
                        onTap: () => openLink(context, 'mailto:${p['email']}'),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// What decides first: until when, when, and where.
class _KeyFacts extends StatelessWidget {
  const _KeyFacts(this.o, this.days);
  final Opportunity o;
  final int days;

  @override
  Widget build(BuildContext context) {
    final trip = formatRange(o.startDate, o.endDate);
    final length = o.startDate == null || o.endDate == null ? 0 : daysUntil(o.endDate!, o.startDate!) + 1;
    Widget tile(Widget child, {Color? color}) => Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? context.look.card,
        border: color == null ? Border.all(color: context.look.line) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: MediaQuery.withNoTextScaling(child: child),
    );
    Widget fact(Widget tile, String title, String text) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            ExcludeSemantics(child: tile),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleMedium),
                  Text(text, style: context.text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final near = days >= 0 && days <= 7;
    final ink = near ? const Color(0xFF1A1A1A) : context.colors.onSurface;
    return Column(
      children: [
        fact(
          tile(
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${o.deadline.day}', style: context.text.titleLarge!.copyWith(height: 1.05, color: ink)),
                Text(monthName(o.deadline).substring(0, 3), style: context.text.labelSmall!.copyWith(height: 1.2, color: ink)),
              ],
            ),
            color: near ? sun : null,
          ),
          daysLeft(days),
          'Son tarix ${formatDate(o.deadline)}, ${weekday(o.deadline)}',
        ),
        if (trip.isNotEmpty)
          fact(tile(Icon(Icons.date_range_outlined, color: context.look.muted)), trip, length > 1 ? 'Proqram $length gün çəkir' : 'Proqramın tarixi'),
        if (o.place.isNotEmpty)
          fact(
            tile(
              o.isOnline || Content.all.places[o.country] == null
                  ? Icon(o.isOnline ? Icons.wifi_rounded : Icons.place_outlined, color: context.look.muted)
                  : Text(Content.all.places[o.country]!.flag, style: const TextStyle(fontSize: 24)),
            ),
            o.isOnline || o.city.isEmpty ? o.place : o.city,
            o.isOnline ? 'Evdən qoşulursan' : (o.city.isEmpty ? 'Keçirildiyi ölkə' : o.country),
          ),
      ],
    );
  }
}

/// The first lines, and the rest when asked for.
class _Description extends StatefulWidget {
  const _Description(this.text);
  final String text;

  @override
  State<_Description> createState() => _DescriptionState();
}

class _DescriptionState extends State<_Description> {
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

class _Facts extends StatelessWidget {
  const _Facts(this.o);
  final Opportunity o;

  @override
  Widget build(BuildContext context) {
    final rows = [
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
                          Text(value, style: context.text.titleSmall!.copyWith(color: label == 'Xərclər' && o.fullyFunded ? context.look.good : null)),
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

/// Status, steps and a private note, for openings on the person's list.
class _MyApplication extends StatefulWidget {
  const _MyApplication({super.key, required this.item, required this.entry});
  final Opportunity item;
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

  Future<void> _update(Map<String, dynamic> values) => StoreScope.read(context).change(Change.update(Section.saved, widget.item.id, values));

  Future<void> _saveNote() async {
    final text = _note.text.trim();
    if (text == widget.entry.note) return;
    await attempt(context, () => _update({'note': text}));
  }

  @override
  Widget build(BuildContext context) {
    final accepted = widget.entry.status == 'accepted';
    final steps = checklistFor(widget.item, accepted: accepted);
    final ticked = widget.entry.checklist;
    final done = steps.keys.where(ticked.contains).length;
    return PopScope(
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
                    onSelected: (_) async {
                      if (await attempt(context, () => StoreScope.read(context).setStatus(widget.item.id, id)) && context.mounted) {
                        offerStory(context, widget.item, id);
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('${accepted ? 'Səfərə hazırlıq' : 'Müraciət hazırlığı'}: $done/${steps.length}', style: context.text.titleSmall),
            for (final MapEntry(key: id, value: name) in steps.entries)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                controlAffinity: ListTileControlAffinity.leading,
                value: ticked.contains(id),
                title: Text(name, style: context.text.bodyMedium),
                onChanged: (on) => attempt(
                  context,
                  () => _update({
                    'checklist': on!
                        ? [...ticked, id]
                        : [
                            for (final t in ticked)
                              if (t != id) t,
                          ],
                  }),
                ),
              ),
            const SizedBox(height: 10),
            Text('Qeydlərim', style: context.text.titleSmall),
            const SizedBox(height: 6),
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
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SelectableText(o.sendingOrgContact, style: context.text.titleSmall),
                  )
                : TextButton(style: flatButton, onPressed: () => openLink(context, link), child: Text(o.sendingOrgContact)),
        ],
      ),
    );
  }
}
