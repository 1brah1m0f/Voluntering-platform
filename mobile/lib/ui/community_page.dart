import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'common.dart';

const _kinds = {'volunteer': 'Könüllü', 'organization': 'Təşkilat'};

/// People and organisations that made a community profile. For signed-in members, as on the site.
class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('İcma')),
    body: StoreScope.of(context).signedIn
        ? const _People()
        : Center(
            child: EmptyNote(
              icon: Icons.groups_rounded,
              title: 'İcmanı görmək üçün daxil ol',
              text: 'Dostlarını, könüllüləri və təşkilatları tap, əlaqədə qal.',
              button: 'Daxil ol və ya hesab yarat',
              onPressed: () => openAuth(context),
            ),
          ),
  );
}

class _People extends StatefulWidget {
  const _People({this.of});

  /// Somebody's page, with their followers; null: the whole community.
  final Map<String, dynamic>? of;

  @override
  State<_People> createState() => _PeopleState();
}

class _PeopleState extends State<_People> {
  static const _page = 24;
  late final Store _store = StoreScope.read(context);
  late String _tab = widget.of == null ? 'all' : 'followers';
  late Map<String, dynamic>? _person = widget.of;
  String _search = '';
  String? _kind;
  Map<String, dynamic>? _me;
  bool _meKnown = false;
  List<Map<String, dynamic>> _people = [];
  bool _more = false;
  bool _loading = true;
  String? _error;
  Timer? _typing;
  int _request = 0;

  /// Only the plain first page is kept for offline use.
  bool get _plain => widget.of == null && _tab == 'all' && _search.isEmpty && _kind == null;

  @override
  void initState() {
    super.initState();
    if (_store.kept('community') case final List<dynamic> kept when _plain) _people = kept.cast();
    _load();
  }

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _fetch(int offset) => _store.backend.community(
    search: _search,
    kind: _kind,
    relation: _tab == 'all' ? null : _tab,
    personId: '${widget.of?['id'] ?? _store.userId}',
    offset: offset,
  );

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final people = await _fetch(0);
      final me = await _store.backend.member(_store.userId!);
      final person = widget.of == null ? null : await _store.backend.member('${widget.of!['id']}');
      if (!mounted || request != _request) return;
      if (_plain) _store.keep('community', people);
      setState(() {
        _people = people;
        _more = people.length == _page;
        _me = me;
        _meKnown = true;
        _person = person;
      });
    } on AppError catch (e) {
      if (mounted && request == _request) setState(() => _error = e.message);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final request = _request;
    await attempt(context, () async {
      final next = await _fetch(_people.length);
      if (!mounted || request != _request) return;
      final known = {for (final p in _people) p['id']};
      setState(() {
        _people = [
          ..._people,
          for (final p in next)
            if (!known.contains(p['id'])) p,
        ];
        _more = next.length == _page;
      });
    });
  }

  Future<void> _follow(Map<String, dynamic> p) async {
    if (_me == null) return _edit();
    if (await attempt(context, () => _store.backend.follow('${p['id']}', p['is_following'] != true))) await _load();
  }

  Future<void> _edit() async {
    final changed = await openPage<bool>(context, _EditMember(_me));
    if (changed ?? false) await _load();
  }

  void _choose(VoidCallback change) {
    setState(change);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final person = _person;
    return PageList(
      onRefresh: _load,
      children: [
        if (person != null) ...[_header(context, person), const SizedBox(height: 18)],
        if (widget.of == null) ...[
          Text('Dostlarını, könüllüləri və təşkilatları tap, əlaqədə qal.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          const SizedBox(height: 12),
          if (_meKnown && _me == null)
            Notice(
              'İzləmək və icmada görünmək üçün əvvəlcə icma profilini yarat.',
              icon: Icons.person_add_alt_rounded,
              button: 'İcma profilini yarat',
              onPressed: _edit,
            )
          else if (_me != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(style: flatButton, onPressed: _edit, child: const Text('İcma profilini redaktə et')),
            ),
          const SizedBox(height: 10),
          TextField(
            maxLength: 100,
            decoration: const InputDecoration(hintText: 'Adla axtar', counterText: '', prefixIcon: Icon(Icons.search_rounded)),
            onChanged: (text) {
              _typing?.cancel();
              _typing = Timer(const Duration(milliseconds: 300), () => _choose(() => _search = text.trim()));
            },
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 8,
          children: [
            for (final (id, name) in [
              if (widget.of == null) ('all', 'Üzvlər'),
              ('followers', 'İzləyicilər${person == null ? '' : ' ${person['followers_count']}'}'),
              ('following', widget.of == null ? 'İzlədiklərim' : 'İzlədikləri${person == null ? '' : ' ${person['following_count']}'}'),
            ])
              ChoiceChip(label: Text(name), selected: _tab == id, onSelected: (_) => _choose(() => _tab = id)),
            if (widget.of == null)
              for (final MapEntry(key: id, value: name) in _kinds.entries)
                FilterChip(label: Text(name), selected: _kind == id, onSelected: (on) => _choose(() => _kind = on ? id : null)),
          ],
        ),
        const SizedBox(height: 8),
        if (_error != null) Notice(_error!, icon: Icons.cloud_off_rounded, color: context.look.soon, button: 'Yenidən yoxla', onPressed: _load),
        if (_loading && _people.isEmpty)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!_loading && _people.isEmpty && _error == null) const EmptyNote(icon: Icons.groups_outlined, title: 'Hələ burada profil yoxdur.'),
        for (final p in _people)
          Padding(
            key: ValueKey(p['id']),
            padding: const EdgeInsets.only(top: 10),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              onTap: () => openPage<void>(
                context,
                Scaffold(
                  appBar: AppBar(),
                  body: _People(of: p),
                ),
              ),
              child: Row(
                children: [
                  Avatar(url: '${p['avatar_url'] ?? ''}', name: '${p['display_name']}', size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p['display_name']}', style: context.text.titleSmall),
                        Text(
                          '${p['bio'] ?? ''}'.isEmpty ? _kinds[p['kind']] ?? '' : '${p['bio']}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (p['id'] != _store.userId) TextButton(onPressed: () => _follow(p), child: Text(p['is_following'] == true ? 'İzləyirsən' : 'İzlə')),
                ],
              ),
            ),
          ),
        if (_more) TextButton(onPressed: _loadMore, child: const Text('Daha çox göstər')),
      ],
    );
  }

  Widget _header(BuildContext context, Map<String, dynamic> p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Avatar(url: '${p['avatar_url'] ?? ''}', name: '${p['display_name']}', size: 68),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['display_name']}', style: context.text.titleLarge),
                Text(_kinds[p['kind']] ?? '', style: context.text.bodySmall),
              ],
            ),
          ),
        ],
      ),
      if ('${p['bio'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 12), Text('${p['bio']}', style: context.text.bodyLarge)],
      if (p['kind'] == 'organization') ...[
        const SizedBox(height: 6),
        Text('Profil növünü üzv özü seçir; təşkilatın təsdiqləndiyini bildirmir.', style: context.text.bodySmall),
      ],
      if (p['id'] != _store.userId) ...[
        const SizedBox(height: 14),
        p['is_following'] == true
            ? OutlinedButton(onPressed: () => _follow(p), child: const Text('İzləmədən çıx'))
            : FilledButton(onPressed: () => _follow(p), child: const Text('İzlə')),
      ],
    ],
  );
}

class _EditMember extends StatefulWidget {
  const _EditMember(this.member);
  final Map<String, dynamic>? member;

  @override
  State<_EditMember> createState() => _EditMemberState();
}

class _EditMemberState extends State<_EditMember> {
  late final Store _store = StoreScope.read(context);
  late final _name = TextEditingController(text: '${widget.member?['display_name'] ?? _store.profile?.fullName ?? ''}');
  late final _bio = TextEditingController(text: '${widget.member?['bio'] ?? ''}');
  late String _kind = '${widget.member?['kind'] ?? 'volunteer'}';
  late bool _photo = '${widget.member?['avatar_url'] ?? ''}'.isNotEmpty;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() => _busy = true);
    final done = await attempt(context, task);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) Navigator.pop(context, true);
  }

  Future<void> _save() {
    if (_name.text.trim().isEmpty) {
      showMessage(context, 'Görünən adını yaz.');
      return Future.value();
    }
    final own = _store.profile?.avatarUrl ?? '';
    final url = own.isEmpty ? '${widget.member?['avatar_url'] ?? ''}' : own;
    return _run(
      () => _store.backend.publishMember({
        'display_name': _name.text.trim(),
        'bio': _bio.text.trim(),
        'kind': _kind,
        'avatar_url': _photo && url.startsWith('https://') ? url : '',
      }),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('İcma profili')),
    body: PageList(
      children: [
        const Notice(
          'Adın, seçdiyin şəklin, qısa məlumatın və izləmə əlaqələrin daxil olmuş üzvlərə görünəcək. E-poçtun və müraciətlərin paylaşılmır.',
          icon: Icons.lock_outline_rounded,
        ),
        const SizedBox(height: 18),
        Labelled(
          'Görünən ad',
          TextField(
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(counterText: ''),
          ),
        ),
        const SizedBox(height: 16),
        Labelled(
          'Qısa məlumat',
          TextField(
            controller: _bio,
            maxLength: 500,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(counterText: ''),
          ),
        ),
        const SizedBox(height: 16),
        Text('Profil növü', style: context.text.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [for (final MapEntry(key: id, value: name) in _kinds.entries) ButtonSegment(value: id, label: Text(name))],
          selected: {_kind},
          onSelectionChanged: (k) => setState(() => _kind = k.first),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Hesabımdakı profil şəklini paylaş', style: context.text.bodyMedium),
          value: _photo,
          onChanged: (on) => setState(() => _photo = on),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Yadda saxla')),
        if (widget.member != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.look.urgent),
            onPressed: _busy
                ? null
                : () async {
                    if (await confirm(context, 'İcma profilin və bütün izləmə əlaqələrin silinəcək. Davam edilsin?', 'Sil')) {
                      await _run(_store.backend.removeMember);
                    }
                  },
            child: const Text('İcma profilini sil'),
          ),
      ],
    ),
  );
}
