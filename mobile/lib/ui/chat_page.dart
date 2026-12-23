import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/chat.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';
import 'ai_pages.dart';
import 'auth_page.dart';
import 'common.dart';
import 'opportunity_card.dart';

/// Questions about the openings. With an account the AI on the server answers; without one, without
/// internet or when the day's uses are over, the app answers from its own list and says so.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, this.about});

  /// The opening the questions are about; its conversation isn't kept.
  final Opportunity? about;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _kept = 'chat';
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
    ChatLine? answer;
    var source = 'Cavab fürsətlər siyahısından hazırlanıb';
    if (_store.signedIn && !_noServer) {
      setState(() => _busy = true);
      try {
        final reply = await _store.backend.ai({
          'action': 'chat',
          'lang': 'az',
          'opportunityId': ?widget.about?.id,
          'messages': [
            for (final l in _lines.skip(_lines.length > 11 ? _lines.length - 11 : 0))
              {'role': l.mine ? 'user' : 'assistant', 'text': l.text.length > 600 && l.mine ? l.text.substring(0, 600) : l.text},
          ],
        });
        _left = (reply['remaining'] as num?)?.toInt();
        if (reply['result'] case {'answer': final String said} && final Map<dynamic, dynamic> result when said.trim().isNotEmpty) {
          answer = ChatLine(said.trim(), ids: texts(result['opportunity_ids']), next: texts(result['follow_up']).take(3).toList());
        }
      } on AppError catch (e) {
        if (const {'bad_request', 'not_configured'}.contains(e.code)) _noServer = true;
        if (e.code == 'daily_limit') source = 'Bu günkü AI limiti bitib. $source';
        if (e.offline) source = 'İnternet yoxdur. $source';
      }
      if (!mounted) return;
      setState(() => _busy = false);
      if (account != _store.userId) return;
    }
    final own = answerFromList(
      text,
      open: _store.opportunities.where(_store.isOpen).toList(),
      now: _store.now,
      before: _before,
      profile: _store.profile,
      about: widget.about,
      source: source,
    );
    _before = own.wish;
    _add(answer ?? own.line);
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
    if (widget.about == null && store.question != null && store.tab == 2) {
      final question = store.question!;
      store.question = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask(question));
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
                ? _Welcome(about: widget.about, onAsk: _ask)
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
  const _Welcome({required this.about, required this.onAsk});
  final Opportunity? about;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final open = store.opportunities.where(store.isOpen).toList();
    final questions = about == null
        ? suggestions(open, store.now).take(4).toList()
        : const ['Son tarix nə vaxtdır?', 'Xərcləri kim qarşılayır?', 'Yaş həddi var?', 'Necə müraciət edim?'];
    return PageList(
      children: [
        if (about case final o?) ...[
          OpportunityRow(o),
          const SizedBox(height: 22),
          Text('Bu fürsət haqqında nə bilmək istəyirsən?', style: context.text.headlineSmall),
        ] else ...[
          const SizedBox(height: 6),
          Text('Birlikdə proqram tapaq', style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'Ölkəni, mövzunu, ayı və ya yaşını yaz. Cavablar Openly-dəki açıq fürsətlərə əsaslanır.',
            style: context.text.bodyMedium!.copyWith(color: context.look.muted),
          ),
        ],
        const SizedBox(height: 18),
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
              borderRadius: BorderRadius.circular(18).copyWith(
                bottomRight: mine ? const Radius.circular(5) : null,
                bottomLeft: mine ? null : const Radius.circular(5),
              ),
            ),
            child: SelectableText(line.text, style: context.text.bodyMedium!.copyWith(color: mine ? context.colors.onPrimary : null)),
          ),
          for (final o in openings) Padding(padding: const EdgeInsets.only(top: 8), child: OpportunityRow(o)),
          if (line.source.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(line.source, style: context.text.labelSmall!.copyWith(color: context.look.muted)),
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
