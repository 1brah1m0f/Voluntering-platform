import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/person.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';

const _colors = {
  'yellow': ('Sarı', Color(0xFFE0A100)),
  'mint': ('Yaşıl', Color(0xFF00874A)),
  'sky': ('Mavi', Color(0xFF0A7CC0)),
  'pink': ('Çəhrayı', Color(0xFFD0406F)),
  'lilac': ('Bənövşəyi', Color(0xFF7A45D6)),
};

Color _background(BuildContext context, String color) => Color.alphaBlend((_colors[color] ?? _colors['yellow']!).$2.withValues(alpha: 0.13), context.look.card);

/// Private notes. Written without internet too.
class NotesPage extends StatelessWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final notes = StoreScope.of(context).notes;
    return Scaffold(
      appBar: AppBar(title: const Text('Qeydlərim')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editNote(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni qeyd'),
      ),
      body: PageList(
        children: [
          Text('Yalnız sən görürsən: fikirlər, xatırlatmalar, müraciət planları.', style: context.text.bodySmall),
          const SizedBox(height: 14),
          if (notes.isEmpty) const EmptyNote(icon: Icons.sticky_note_2_outlined, title: 'Hələ qeyd yoxdur'),
          for (final note in notes) Padding(key: ValueKey(note.id), padding: const EdgeInsets.only(bottom: 10), child: _NoteCard(note)),
          // Room for the button.
          const SizedBox(height: 72),
        ],
      ),
    );
  }
}

/// The newest note on the first page, or an invitation to write one.
class NoteTile extends StatelessWidget {
  const NoteTile(this.note, {super.key});
  final Note? note;

  @override
  Widget build(BuildContext context) => note == null
      ? LinkPanel([
          LinkRow(icon: Icons.edit_note_rounded, title: 'Yeni qeyd yaz', subtitle: 'Məs.: Cümə günü pasport üçün ASAN-a get', onTap: () => editNote(context)),
        ])
      : _NoteCard(note!);
}

class _NoteCard extends StatelessWidget {
  const _NoteCard(this.note);
  final Note note;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    return Material(
      color: _background(context, note.color),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => editNote(context, note),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(note.body, style: context.text.bodyMedium),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(formatMoment(note.updatedAt), style: context.text.bodySmall!.copyWith(color: context.colors.onSurface.withValues(alpha: 0.75))),
                  ),
                  IconButton(
                    tooltip: note.pinned ? 'Sancağı götür' : 'Sanc',
                    onPressed: () => attempt(context, () => store.change(Change.update(Section.notes, note.id, {'pinned': !note.pinned}))),
                    icon: Icon(
                      note.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                      size: 20,
                      color: note.pinned ? context.colors.primary : context.look.muted,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Qeydi sil',
                    onPressed: () async {
                      if (await confirm(context, 'Bu qeyd silinsin?', 'Sil') && context.mounted) {
                        await attempt(context, () => store.change(Change.delete(Section.notes, note.id)));
                      }
                    },
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: context.look.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> editNote(BuildContext context, [Note? note]) async {
  final result = await showModalBottomSheet<(String, String)>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _NoteEditor(note),
  );
  if (result == null || !context.mounted) return;
  final (body, color) = result;
  final store = StoreScope.read(context);
  await attempt(context, () => note == null ? store.addNote(body, color) : store.change(Change.update(Section.notes, note.id, {'body': body, 'color': color})));
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor(this.note);
  final Note? note;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _body = TextEditingController(text: widget.note?.body);
  late String _color = _colors.containsKey(widget.note?.color) ? widget.note!.color : 'yellow';

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _body,
          autofocus: true,
          minLines: 4,
          maxLines: 10,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          style: context.text.bodyLarge,
          decoration: InputDecoration(hintText: 'Yeni qeyd yaz…', counterText: '', fillColor: _background(context, _color)),
        ),
        const SizedBox(height: 8),
        Wrap(
          children: [
            for (final MapEntry(key: id, value: (name, color)) in _colors.entries)
              Semantics(
                selected: _color == id,
                child: IconButton(
                  tooltip: name,
                  onPressed: () => setState(() => _color = id),
                  icon: Icon(_color == id ? Icons.check_circle_rounded : Icons.circle, color: color, size: 28),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: _body,
          builder: (context, _) => FilledButton(
            onPressed: _body.text.trim().isEmpty ? null : () => Navigator.pop(context, (_body.text.trim(), _color)),
            child: const Text('Yadda saxla'),
          ),
        ),
      ],
    ),
  );
}
