import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/chat.dart';
import '../data/content.dart';
import '../data/dates.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';
import 'ai_pages.dart';
import 'auth_page.dart';
import 'common.dart';
import 'learn_pages.dart';
import 'local_pages.dart';
import 'opportunity_card.dart';

/// Questions about the openings. Most have a template, answered at once from the list on the phone.
/// The rest go to the AI on the server, when the person has an account and there is internet.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, this.about});

  /// The opening the questions are about; its conversation isn't kept.
  final Opportunity? about;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _kept = 'chat';
  static const _turns = 'chat_turns';
  static const _ownSource = 'Cavab fürsətlər siyahısından hazırlanıb';
  final _text = TextEditingController();
  final _scroll = ScrollController();
  late final Store _store = StoreScope.read(context);
  late String? _account = _store.userId;
  late List<ChatLine> _lines = _read();
  Wish _before = const Wish();
  bool _busy = false;
  int? _left;

  /// The server doesn't know the chat yet, so it isn't asked again until the app is reopened.
  static bool _noServer = false;

  List<ChatLine> _read() => widget.about != null || _store.kept(_kept) is! List ? [] : [for (final j in _store.kept(_kept)! as List) ?ChatLine.fromJson(j)];

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _add(ChatLine line) {
    setState(() => _lines = [..._lines.skip(_lines.length > 60 ? 2 : 0), line]);
    if (widget.about == null) _store.keep(_kept, _lines);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      // The list is upside down: its start is the newest message.
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  Future<void> _ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || _busy) return;
    _text.clear();
    _add(ChatLine(text, mine: true));
    final account = _account;
    final turn = _store.kept(_turns) is int ? _store.kept(_turns)! as int : 0;
    _store.keep(_turns, turn + 1);
    Reply own(String source) => answerFromList(
      Asked(
        text,
        open: _store.opportunities.where(_store.isOpen),
        now: _store.now,
        saved: _store.saved,
        profile: _store.profile,
        about: widget.about,
        before: _before,
        shown: [for (final l in _lines) ...l.ids],
        turn: turn,
        source: source,
      ),
    );
    var reply = own(_ownSource);
    ChatLine? answer;
    if (!reply.sure && _store.signedIn && !_noServer) {
      setState(() => _busy = true);
      try {
        final said = await _store.backend.ai({
          'action': 'chat',
          'lang': 'az',
          'opportunityId': ?widget.about?.id,
          'messages': [
            for (final l in _lines.skip(_lines.length > 11 ? _lines.length - 11 : 0))
              {'role': l.mine ? 'user' : 'assistant', 'text': l.text.length > 600 && l.mine ? l.text.substring(0, 600) : l.text},
          ],
        });
        _left = (said['remaining'] as num?)?.toInt();
        if (said['result'] case {'answer': final String text} && final Map<dynamic, dynamic> result when text.trim().isNotEmpty) {
          answer = ChatLine(text.trim(), ids: texts(result['opportunity_ids']), next: texts(result['follow_up']).take(3).toList());
        }
      } on AppError catch (e) {
        if (const {'bad_request', 'not_configured'}.contains(e.code)) _noServer = true;
        if (e.code == 'daily_limit') reply = own('Bu günkü AI limiti bitib. $_ownSource');
        if (e.offline) reply = own('İnternet yoxdur. $_ownSource');
      }
      if (!mounted) return;
      setState(() => _busy = false);
      if (account != _store.userId) return;
    }
    _before = reply.wish;
    _add(answer ?? reply.line);
  }

  void _clear() {
    setState(() {
      _lines = [];
      _before = const Wish();
    });
    _store.keep(_kept, const <Object>[]);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (store.userId != _account) {
      _account = store.userId;
      _lines = _read();
      _before = const Wish();
      _left = null;
    }
    final margin = sideMargin(context);
    final next = _lines.isEmpty || _busy ? const <String>[] : _lines.last.next;
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI köməkçi'),
        actions: [
          if (_lines.isNotEmpty)
            IconButton(
              tooltip: 'Söhbəti təmizlə',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () async {
                if (await confirm(context, 'Bu söhbət silinsin?', 'Sil')) _clear();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _lines.isEmpty
                ? _Welcome(about: widget.about, turn: store.now.day + (store.kept(_turns) is int ? store.kept(_turns)! as int : 0), onAsk: _ask)
                : ListView(
                    controller: _scroll,
                    reverse: true,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(margin, 16, margin, 12),
                    children: [
                      if (next.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 8,
                            children: [for (final q in next) ActionChip(label: Text(q), onPressed: () => _ask(q))],
                          ),
                        ),
                      if (_busy) const _Thinking(),
                      for (final (i, line) in _lines.indexed.toList().reversed) _Bubble(line, key: ValueKey(i)),
                    ],
                  ),
          ),
          Material(
            color: context.look.card,
            shape: Border(top: BorderSide(color: context.look.line)),
            child: SafeArea(
              top: false,
              // The tabs already keep away from the edge.
              bottom: widget.about != null,
              child: Padding(
                padding: EdgeInsets.fromLTRB(margin, 10, margin - 6, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 600,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.send,
                            onSubmitted: _ask,
                            decoration: InputDecoration(
                              hintText: widget.about == null ? 'Sualını yaz…' : 'Bu fürsət haqqında soruş…',
                              counterText: '',
                              fillColor: context.look.page,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(color: context.colors.outline),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(color: context.colors.primary, width: 2),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ListenableBuilder(
                          listenable: _text,
                          builder: (context, _) => IconButton.filled(
                            tooltip: 'Göndər',
                            onPressed: _busy || _text.text.trim().isEmpty ? null : () => _ask(_text.text),
                            icon: const Icon(Icons.arrow_upward_rounded),
                          ),
                        ),
                      ],
                    ),
                    if (_left != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Text('Bu gün $_left AI cavabı qalıb', style: context.text.labelSmall!.copyWith(color: context.look.muted)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Before the first question: what can be asked.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.about, required this.turn, required this.onAsk});
  final Opportunity? about;

  /// Another greeting on another day.
  final int turn;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final open = store.opportunities.where(store.isOpen).toList();
    final best = about != null ? null : recommend(Asked('', open: open, now: store.now, saved: store.saved, profile: store.profile, turn: turn));
    final questions = about == null
        ? suggestions(open, store.now, saved: store.saved, turn: turn).take(5).toList()
        : const ['Son tarix nə vaxtdır?', 'Xərcləri kim qarşılayır?', 'Yaş həddi var?', 'Necə müraciət edim?'];
    return PageList(
      children: [
        if (about case final o?) ...[
          OpportunityCard(o),
          const SizedBox(height: 24),
          Text('Bu fürsət haqqında nə bilmək istəyirsən?', style: context.text.headlineSmall),
        ] else ...[
          const SizedBox(height: 6),
          Text('Birlikdə proqram tapaq', style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'Ölkəni, mövzunu, ayı və ya yaşını yaz. Cavablar ${open.length} açıq fürsətə əsaslanır${store.loadedAt == null ? '' : ', siyahı ${formatMoment(store.loadedAt!)} yenilənib'}.',
            style: context.text.bodyMedium!.copyWith(color: context.look.muted),
          ),
        ],
        if (best != null) ...[
          const SizedBox(height: 20),
          Text(best.text, style: context.text.bodyLarge),
          const SizedBox(height: 12),
          OpportunityCard(best.item),
        ],
        SizedBox(height: about == null ? 24 : 18),
        if (about == null) ...[Text('Bunları soruşa bilərsən', style: context.text.titleLarge), const SizedBox(height: 12)],
        for (final q in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              onTap: () => onAsk(q),
              child: Row(
                children: [
                  Expanded(child: Text(q, style: context.text.titleSmall)),
                  Icon(Icons.north_east_rounded, size: 19, color: context.colors.primary),
                ],
              ),
            ),
          ),
        if (about == null) ...[
          const Heading('Müraciətə hazırlaş'),
          LinkPanel([
            LinkRow(
              icon: Icons.edit_note_rounded,
              title: 'Motivasiya məktubu və yoxlama',
              subtitle: 'Seçdiyin fürsət üçün məktub yaz, CV-ni yoxlat',
              onTap: () => openPage<void>(context, const AiPage()),
            ),
          ]),
        ],
        if (!store.signedIn) ...[
          const SizedBox(height: 16),
          Notice(
            'Hesabsız cavablar fürsətlər siyahısından gəlir. Daxil olsan, AI ilə tam söhbət edə bilərsən.',
            icon: Icons.auto_awesome_rounded,
            button: 'Daxil ol və ya hesab yarat',
            onPressed: () => openAuth(context),
          ),
        ],
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.line, {super.key});
  final ChatLine line;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = line.mine;
    final openings = [for (final id in line.ids) ?store.find(id)];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 720) * 0.82),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            decoration: BoxDecoration(
              color: mine ? context.colors.primary : context.look.card,
              border: mine ? null : Border.all(color: context.look.line),
              borderRadius: BorderRadius.circular(18)
                  .copyWith(bottomRight: mine ? const Radius.circular(5) : null, bottomLeft: mine ? null : const Radius.circular(5)),
            ),
            child: SelectableText(line.text, style: context.text.bodyMedium!.copyWith(color: mine ? context.colors.onPrimary : null)),
          ),
          if (openings.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: OpeningGroup(openings)),
          if (Content.all.guide(line.guide) case final guide?) Padding(padding: const EdgeInsets.only(top: 8), child: GuideCard(guide)),
          if (Content.all.localPrograms.where((p) => p.id == line.local).firstOrNull case final p?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: LinkPanel([LinkRow(icon: Icons.volunteer_activism_rounded, title: p.name, onTap: () => openPage<void>(context, LocalProgramPage(p)))]),
            ),
          if (line.source.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Semantics(
                container: true,
                child: Text(line.source, style: context.text.labelSmall!.copyWith(color: context.look.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14, left: 4),
    child: Semantics(
      liveRegion: true,
      child: Row(
        children: [
          const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4)),
          const SizedBox(width: 12),
          Text('Fürsətlərə baxıram…', style: context.text.bodySmall),
        ],
      ),
    ),
  );
}
