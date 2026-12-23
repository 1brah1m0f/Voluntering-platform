import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xml/xml.dart';

import '../data/backend.dart';
import '../data/content.dart';
import '../data/dates.dart';
import '../data/filters.dart';
import '../data/model.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'calendar_page.dart';
import 'common.dart';
import 'opportunity_card.dart';
import 'profile_page.dart';
import 'shell.dart';

List<String> texts(Object? v) => v is List ? [for (final x in v) '$x'] : const [];
List<Map<String, dynamic>> maps(Object? v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// One conversation with the assistant on the server: waiting, the error, and what is left for today.
mixin AiCalls<T extends StatefulWidget> on State<T> {
  bool aiBusy = false;
  String? aiError;
  int? aiLeft;

  Future<Map<String, dynamic>?> askAi(Map<String, dynamic> request) async {
    if (aiBusy) return null;
    FocusScope.of(context).unfocus();
    setState(() {
      aiBusy = true;
      aiError = null;
    });
    try {
      final reply = await StoreScope.read(context).backend.ai({'lang': 'az', ...request});
      aiLeft = (reply['remaining'] as num?)?.toInt();
      return (reply['result'] as Map?)?.cast<String, dynamic>();
    } on AppError catch (e) {
      aiError = e.message;
      return null;
    } finally {
      if (mounted) setState(() => aiBusy = false);
    }
  }

  List<Widget> aiStatus() => [
    if (aiBusy) ...[
      const SizedBox(height: 16),
      Semantics(
        liveRegion: true,
        child: Row(
          children: [
            const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: 12),
            Text('AI düşünür…', style: context.text.bodyMedium),
          ],
        ),
      ),
    ],
    if (aiError != null) ...[const SizedBox(height: 16), Notice(aiError!, icon: Icons.error_outline_rounded, color: context.look.urgent)],
    if (aiLeft != null) ...[const SizedBox(height: 12), Text('Bu gün $aiLeft AI istifadəsi qalıb', style: context.text.bodySmall)],
  ];
}

/// A titled list of points in the assistant's answers.
class Points extends StatelessWidget {
  const Points(this.title, this.points, {super.key, this.icon = Icons.check_circle_outline_rounded, this.color});
  final String title;
  final List<String> points;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => points.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty) Text(title, style: context.text.titleSmall),
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 19, color: color ?? context.colors.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(p, style: context.text.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
}

/// Said instead of the AI tools without an account.
class _NeedsAccount extends StatelessWidget {
  const _NeedsAccount();

  @override
  Widget build(BuildContext context) => Notice(
    'AI köməkçi pulsuzdur: gündə 10 istifadə. Başlamaq üçün daxil ol.',
    icon: Icons.auto_awesome_rounded,
    button: 'Daxil ol və ya hesab yarat',
    onPressed: () => openAuth(context),
  );
}

/// The motivation letter for one opening: written by hand, or started from answers to the assistant's questions.
class LetterPage extends StatefulWidget {
  const LetterPage(this.item, {super.key});
  final Opportunity item;

  @override
  State<LetterPage> createState() => _LetterPageState();
}

class _LetterPageState extends State<LetterPage> with AiCalls {
  late final Store _store = StoreScope.read(context);
  late final _text = TextEditingController(text: _store.letter(widget.item.id)?.content);
  late bool _editing = _text.text.isNotEmpty;
  List<Map<String, dynamic>>? _questions;
  var _answers = <TextEditingController>[];
  String _language = 'en';
  Map<String, dynamic>? _draft;

  @override
  void dispose() {
    _text.dispose();
    for (final a in _answers) {
      a.dispose();
    }
    super.dispose();
  }

  bool get _changed => _text.text.trim().isNotEmpty && _text.text != (_store.letter(widget.item.id)?.content ?? '');

  Future<void> _save() async {
    if (!_changed) return;
    await attempt(context, () => _store.change(Change.put(Section.letters, widget.item.id, {'content': _text.text})));
  }

  Future<void> _ask() async {
    final reply = await askAi({'action': 'questions', 'opportunityId': widget.item.id});
    if (reply == null || !mounted) return;
    setState(() {
      _questions = maps(reply['questions']);
      _answers = [for (final _ in _questions!) TextEditingController()];
      _editing = false;
    });
  }

  Future<void> _build() async {
    if (_answers.every((a) => a.text.trim().isEmpty)) return showMessage(context, 'Ən azı bir suala cavab yaz.');
    if (_text.text.trim().isNotEmpty && !await confirm(context, 'Hazırkı məktubun yeni qaralama ilə əvəz olunacaq.', 'Davam et')) return;
    final reply = await askAi({
      'action': 'draft',
      'opportunityId': widget.item.id,
      'letterLang': _language,
      'answers': [
        for (final (i, q) in _questions!.indexed) {'question': q['question'], 'answer': _answers[i].text.trim()},
      ],
    });
    if (reply == null || !mounted) return;
    setState(() {
      _draft = reply;
      _text.text = '${reply['draft'] ?? ''}';
      _editing = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final saved = StoreScope.of(context).letter(widget.item.id);
    return PopScope(
      // Going back also keeps what was typed.
      onPopInvokedWithResult: (_, _) => _save(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Motivasiya məktubu'),
          actions: [
            if (_editing)
              IconButton(
                tooltip: 'Kopyala',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _text.text));
                  if (context.mounted) showMessage(context, 'Kopyalandı');
                },
              ),
          ],
        ),
        body: PageList(
          children: [
            Text(widget.item.title, style: context.text.titleMedium),
            const SizedBox(height: 14),
            if (_editing) ...[
              if (_draft != null) ...[
                Notice(
                  'Bu, başlanğıc nöqtəsidir. [Kvadrat mötərizədəki] yerləri doldur və məktubu öz səsinlə yenidən yaz.',
                  icon: Icons.edit_note_rounded,
                  color: context.look.soon,
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _text,
                minLines: 14,
                maxLines: null,
                maxLength: 12000,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.multiline,
                style: context.text.bodyLarge,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Məktubunu bura yaz və ya yapışdır…', counterText: ''),
              ),
              const SizedBox(height: 8),
              Text(
                _changed ? 'Yadda saxlanmayıb' : (saved == null ? '' : 'Yadda saxlanılıb: ${formatMoment(saved.updatedAt)}'),
                style: context.text.bodySmall!.copyWith(color: _changed ? context.look.soon : null),
              ),
              const SizedBox(height: 10),
              FilledButton(onPressed: _changed ? _save : null, child: const Text('Yadda saxla')),
              const SizedBox(height: 10),
              if (_store.signedIn) OutlinedButton(onPressed: aiBusy ? null : _ask, child: const Text('AI ilə yenidən başla')) else const _NeedsAccount(),
              ...aiStatus(),
              Points('Göndərməzdən əvvəl', texts(_draft?['tips'])),
              Points('Əlavə etməli olduğun məlumat', texts(_draft?['missing_info']), icon: Icons.help_outline_rounded, color: context.look.soon),
            ] else if (_questions == null) ...[
              const Notice(
                'AI hazır məktub yazmır. Əvvəlcə elana uyğun suallar verir, sonra yalnız sənin cavablarından məktubun skeletini qurur. Son sözü sən yazırsan.',
                icon: Icons.auto_awesome_rounded,
              ),
              const SizedBox(height: 16),
              if (_store.signedIn) FilledButton(onPressed: aiBusy ? null : _ask, child: const Text('Sualları hazırla')) else const _NeedsAccount(),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => setState(() => _editing = true), child: const Text('Özüm yazacam')),
              ...aiStatus(),
            ] else ...[
              for (final (i, q) in _questions!.indexed) ...[
                Labelled(
                  '${i + 1}. ${q['question']}',
                  TextField(
                    controller: _answers[i],
                    minLines: 3,
                    maxLines: 8,
                    maxLength: 2000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Konkret yaz: nə etdin, harada, nə öyrəndin…', counterText: ''),
                  ),
                  hint: '${q['why'] ?? ''}',
                ),
                const SizedBox(height: 20),
              ],
              Text('Məktubun dili', style: context.text.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'en', label: Text('İngilis')),
                  ButtonSegment(value: 'az', label: Text('Azərbaycan')),
                ],
                selected: {_language},
                onSelectionChanged: (l) => setState(() => _language = l.first),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: aiBusy ? null : _build, child: const Text('Qaralama hazırla')),
              ...aiStatus(),
            ],
          ],
        ),
      ),
    );
  }
}

/// The assistant compares a letter or a CV with the opening.
class ReviewPage extends StatefulWidget {
  const ReviewPage(this.item, {super.key});
  final Opportunity item;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> with AiCalls {
  static const _maxBytes = 3 * 1024 * 1024;
  final _text = TextEditingController();
  String _type = 'letter';
  ({String name, Uint8List bytes})? _pdf;
  Map<String, dynamic>? _review;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'PDF, DOCX, TXT',
          extensions: ['pdf', 'docx', 'txt'],
          mimeTypes: ['application/pdf', 'text/plain', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    try {
      if (await file.length() > _maxBytes) throw const FormatException('Fayl çox böyükdür (maksimum 3 MB).');
      final bytes = await file.readAsBytes();
      final name = file.name.toLowerCase();
      if (name.endsWith('.pdf')) {
        // Sent as it is, so the layout and scanned pages are read too.
        setState(() => _pdf = (name: file.name, bytes: bytes));
        return;
      }
      final text = name.endsWith('.docx') ? docxText(bytes) : utf8.decode(bytes, allowMalformed: true);
      if (text.trim().isEmpty) throw const FormatException('Faylı oxumaq alınmadı. Başqa fayl seç və ya mətni yapışdır.');
      setState(() {
        _pdf = null;
        _text.text = text.trim().length > 12000 ? text.trim().substring(0, 12000) : text.trim();
      });
    } on FormatException catch (e) {
      if (mounted) showMessage(context, e.message);
    } on Exception {
      if (mounted) showMessage(context, 'Faylı oxumaq alınmadı. Başqa fayl seç və ya mətni yapışdır.');
    }
  }

  Future<void> _send() async {
    final pdf = _pdf;
    if (pdf == null && _text.text.trim().length < 50) return showMessage(context, 'Mətn çox qısadır (ən azı 50 simvol).');
    final reply = await askAi({
      'action': 'review',
      'opportunityId': widget.item.id,
      'docType': _type,
      'text': pdf == null ? _text.text : '',
      if (pdf != null) 'file': {'name': pdf.name, 'mimeType': 'application/pdf', 'data': base64Encode(pdf.bytes)},
    });
    if (reply != null && mounted) setState(() => _review = reply);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final letter = store.letter(widget.item.id);
    return Scaffold(
      appBar: AppBar(title: const Text('Müraciəti yoxlat')),
      body: PageList(
        children: [
          Text(widget.item.title, style: context.text.titleMedium),
          const SizedBox(height: 6),
          Text('AI sənədini bu elanın tələbləri ilə müqayisə edib konkret rəy verir.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          const SizedBox(height: 16),
          if (!store.signedIn)
            const _NeedsAccount()
          else ...[
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'letter', label: Text('Motivasiya məktubu')),
                ButtonSegment(value: 'cv', label: Text('CV')),
              ],
              selected: {_type},
              onSelectionChanged: (t) => setState(() => _type = t.first),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(onPressed: _pick, icon: const Icon(Icons.upload_file_rounded), label: const Text('Fayl seç (PDF, DOCX, TXT)')),
            if (_type == 'letter' && letter != null && _text.text != letter.content)
              TextButton(
                onPressed: () => setState(() {
                  _pdf = null;
                  _text.text = letter.content;
                }),
                child: const Text('Saxladığım məktubu götür'),
              ),
            const SizedBox(height: 10),
            if (_pdf case final pdf?)
              Panel(
                padding: const EdgeInsets.only(left: 16, right: 4),
                child: Row(
                  children: [
                    Icon(Icons.picture_as_pdf_rounded, color: context.colors.primary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(pdf.name, style: context.text.titleSmall)),
                    IconButton(tooltip: 'Faylı çıxar', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _pdf = null)),
                  ],
                ),
              )
            else
              TextField(
                controller: _text,
                minLines: 8,
                maxLines: 16,
                maxLength: 12000,
                decoration: const InputDecoration(hintText: 'Mətni bura yapışdır (ən azı 50 simvol)…', counterText: ''),
              ),
            const SizedBox(height: 14),
            FilledButton(onPressed: aiBusy ? null : _send, child: const Text('Yoxla')),
            ...aiStatus(),
            if (_review != null && !aiBusy) ReviewResult(_review!),
          ],
        ],
      ),
    );
  }
}

/// Plain text of a .docx: a zip with the paragraphs in word/document.xml.
String docxText(Uint8List bytes) {
  const w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
  final file = ZipDecoder().decodeBytes(bytes).findFile('word/document.xml');
  if (file == null) return '';
  final document = XmlDocument.parse(utf8.decode(file.content));
  return [
    for (final p in document.findAllElements('p', namespaceUri: w))
      [
        for (final e in p.descendantElements)
          if (e.name.namespaceUri == w)
            switch (e.name.local) {
              't' => e.innerText,
              'tab' => '\t',
              'br' => '\n',
              _ => '',
            },
      ].join(),
  ].join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

class ReviewResult extends StatelessWidget {
  const ReviewResult(this.review, {super.key});
  final Map<String, dynamic> review;

  @override
  Widget build(BuildContext context) {
    final score = ((review['score'] as num?) ?? 1).round().clamp(1, 10);
    final color = score >= 8 ? context.look.good : (score >= 5 ? context.look.soon : context.look.urgent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Rəy'),
        Panel(
          child: Row(
            children: [
              Semantics(
                label: 'Uyğunluq balı: 10-dan $score',
                excludeSemantics: true,
                child: SizedBox.square(
                  dimension: 68,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: score / 10,
                        strokeWidth: 7,
                        color: color,
                        backgroundColor: context.look.line,
                        strokeCap: StrokeCap.round,
                      ),
                      Center(
                        child: Text('$score/10', textScaler: TextScaler.noScaling, style: context.text.titleMedium),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text('${review['verdict'] ?? ''}', style: context.text.bodyMedium)),
            ],
          ),
        ),
        Points('Güclü tərəflər', texts(review['strengths']), color: context.look.good),
        if (maps(review['issues']).isNotEmpty) ...[const SizedBox(height: 18), Text('Düzəltməli olduğun yerlər', style: context.text.titleSmall)],
        for (final issue in maps(review['issues']))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ('${issue['quote'] ?? ''}'.isNotEmpty) ...[
                    Text('“${issue['quote']}”', style: context.text.bodySmall!.copyWith(fontStyle: FontStyle.italic)),
                    const SizedBox(height: 8),
                  ],
                  Text('${issue['problem'] ?? ''}', style: context.text.bodyMedium),
                  const SizedBox(height: 8),
                  Text('Təklif: ${issue['suggestion'] ?? ''}', style: context.text.bodyMedium!.copyWith(color: context.colors.primary)),
                ],
              ),
            ),
          ),
        Points('Komissiya bunu axtaracaq', texts(review['missing']), icon: Icons.help_outline_rounded, color: context.look.soon),
      ],
    );
  }
}

/// What the assistant can do, for which openings, and ready answers about Openly that work offline.
class AiPage extends StatelessWidget {
  const AiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = sortByDeadline(store.opportunities.where((o) => store.isOpen(o) && const {'saved', 'applied'}.contains(store.saved[o.id]?.status)), store.now);
    final about = store.profile?.about.length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('AI köməkçi')),
      body: PageList(
        children: [
          Text('Motivasiya məktubunu öz hekayənlə qur və göndərməzdən əvvəl yoxlat.', style: context.text.bodyLarge),
          const SizedBox(height: 16),
          if (!store.signedIn)
            const _NeedsAccount()
          else ...[
            const _Quota(),
            if (store.profile != null)
              Notice(
                about == 0
                    ? 'Profilində "Haqqımda" boşdur. Təhsilini, təcrübəni və dillərini yaz, suallar və rəylər daha dəqiq olsun.'
                    : '"Haqqımda" doldurulub ($about simvol). AI suallarını və rəylərini buna görə uyğunlaşdırır.',
                icon: Icons.person_outline_rounded,
                button: 'Profili yenilə',
                onPressed: () => openPage<void>(context, const ProfilePage()),
              ),
          ],
          const Heading('Hansı fürsət üçün?'),
          if (mine.isEmpty)
            Notice(
              'AI konkret elanla işləyir. Bəyəndiyin fürsəti saxla, sonra burada hazırlaş.',
              icon: Icons.bookmark_add_outlined,
              button: 'Fürsətlərə bax',
              onPressed: () => Shell.open(context, Shell.list),
            ),
          for (final o in mine)
            Padding(
              key: ValueKey(o.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: OpportunityCard(
                o,
                showDeadline: true,
                footer: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 12,
                    children: [
                      TextButton(style: flatButton, onPressed: () => openPage<void>(context, LetterPage(o)), child: const Text('Məktub yaz')),
                      TextButton(style: flatButton, onPressed: () => openPage<void>(context, ReviewPage(o)), child: const Text('Yoxlat')),
                    ],
                  ),
                ),
              ),
            ),
          const Heading('Tez-tez verilən suallar'),
          const _Answers(),
        ],
      ),
    );
  }
}

class _Quota extends StatelessWidget {
  const _Quota();

  @override
  Widget build(BuildContext context) => Kept(
    name: 'ai',
    load: () => StoreScope.read(context).backend.ai({'action': 'status'}),
    builder: (context, data, _, _) => switch (data) {
      {'configured': true, 'limit': final num limit, 'remaining': final num left} => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text('Bu gün ${limit.toInt()}-dən ${left.toInt()} AI istifadəsi qalıb', style: context.text.titleSmall),
      ),
      {'configured': false} => const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Notice('AI köməkçi tezliklə aktiv olacaq.', icon: Icons.schedule_rounded),
      ),
      _ => const SizedBox.shrink(),
    },
  );
}

/// Ready answers, found by words. Nothing is sent anywhere.
class _Answers extends StatefulWidget {
  const _Answers();

  @override
  State<_Answers> createState() => _AnswersState();
}

class _AnswersState extends State<_Answers> {
  String _query = '';

  static int _score(Answer a, List<String> words) =>
      a.keywords.toSet().where((k) => words.contains(k) || (k.length >= 4 && words.any((w) => w.startsWith(k)))).length;

  @override
  Widget build(BuildContext context) {
    final words = plain(_query).split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
    final list = [
      for (final a in Content.all.answers)
        if (words.isEmpty || _score(a, words) > 0) a,
    ];
    if (words.isNotEmpty) list.sort((a, b) => _score(b, words) - _score(a, words));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (q) => setState(() => _query = q),
          decoration: const InputDecoration(hintText: 'Sualını yaz, məs.: CV', prefixIcon: Icon(Icons.search_rounded)),
        ),
        const SizedBox(height: 10),
        if (list.isEmpty) Text('Bu suala hazır cavab yoxdur. Başqa sözlə yoxla.', style: context.text.bodyMedium),
        if (list.isNotEmpty)
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final a in list)
                  ExpansionTile(
                    key: ValueKey(a.question),
                    shape: const Border(),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    title: Text(a.question, style: context.text.titleSmall),
                    children: [
                      Text(a.answer, style: context.text.bodyMedium),
                      if (a.page != null) TextButton(style: flatButton, onPressed: () => openSitePage(context, a.page!), child: Text(a.pageLabel!)),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The app's own page for an address of the site.
void openSitePage(BuildContext context, String path) => switch (path) {
  '/app' => Shell.open(context, Shell.list),
  '/app/tracker' => Shell.open(context, Shell.saved),
  '/app/calendar' => openPage<void>(context, const CalendarPage()),
  _ => openPage<void>(context, const ProfilePage()),
};
