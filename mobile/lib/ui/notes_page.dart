import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/filters.dart';
import '../data/person.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';

/// Name, paper and ink of each colour, for the light and the dark theme.
const _colors = {
  'yellow': ('Sarı', Color(0xFFFFEFB8), Color(0xFF46390B)),
  'mint': ('Yaşıl', Color(0xFFCDF0DA), Color(0xFF11402A)),
  'sky': ('Mavi', Color(0xFFD0E6FF), Color(0xFF12365F)),
  'pink': ('Çəhrayı', Color(0xFFFFD9E3), Color(0xFF561F32)),
  'lilac': ('Bənövşəyi', Color(0xFFE6DBFF), Color(0xFF382561)),
};

Color _paper(BuildContext context, String color) {
  final c = _colors[color] ?? _colors['yellow']!;
  return Theme.of(context).brightness == Brightness.dark ? c.$3 : c.$2;
}

Color _ink(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF2F4F8) : const Color(0xFF1F2430);

/// Private notes, like papers on a board. Written without internet too.
class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = StoreScope.of(context).notes;
    final words = plain(_query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final notes = [
      for (final n in all)
        if (words.every(plain(n.body).contains)) n,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Qeydlərim')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editNote(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni qeyd'),
      ),
      body: PageList(
        children: [
          if (all.length > 5) ...[
            TextField(
              onChanged: (q) => setState(() => _query = q),
              decoration: const InputDecoration(hintText: 'Qeydlərdə axtar', prefixIcon: Icon(Icons.search_rounded)),
            ),
            const SizedBox(height: 14),
          ],
          if (all.isEmpty)
            const EmptyNote(
              icon: Icons.sticky_note_2_outlined,
              title: 'Hələ qeyd yoxdur',
              text: 'Fikirlərini, sənəd siyahısını, xatırlatmaları yaz. Yalnız sən görürsən.',
            )
          else if (notes.isEmpty)
            const EmptyNote(icon: Icons.search_off_rounded, title: 'Belə qeyd tapılmadı')
          else
            _Board(notes),
          // Room for the button.
          const SizedBox(height: 72),
        ],
      ),
    );
  }
}

/// Columns of about the same length, so short and long notes lie next to each other.
class _Board extends StatelessWidget {
  const _Board(this.notes);
  final List<Note> notes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = 165 * MediaQuery.textScalerOf(context).scale(15) / 15;
      final count = (box.maxWidth / width).floor().clamp(1, 4);
      final columns = List.generate(count, (_) => <Note>[]);
      final lengths = List.filled(count, 0.0);
      for (final note in notes) {
        var shortest = 0;
        for (var i = 1; i < count; i++) {
          if (lengths[i] < lengths[shortest]) shortest = i;
        }
        columns[shortest].add(note);
        lengths[shortest] += 4 + note.body.length.clamp(0, 260) / 22 + '\n'.allMatches(note.body).length;
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, column) in columns.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Column(
                children: [for (final note in column) Padding(key: ValueKey(note.id), padding: const EdgeInsets.only(bottom: 10), child: NoteCard(note))],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// The newest notes side by side on the first page, and a paper to write a new one.
class NoteStrip extends StatelessWidget {
  const NoteStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final notes = StoreScope.of(context).notes.take(6).toList();
    final width = 156 * MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5).scale(1);
    return Strip(
      children: [
        for (final note in notes) SizedBox(key: ValueKey(note.id), width: width, child: NoteCard(note, lines: 5)),
        SizedBox(
          width: notes.isEmpty ? width * 1.6 : width,
          child: Material(
            color: context.look.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: context.look.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => editNote(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 124),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.edit_note_rounded, size: 28, color: context.colors.primary),
                      const SizedBox(height: 8),
                      Text('Yeni qeyd', style: context.text.titleSmall),
                      if (notes.isEmpty) Text('Məs.: Cümə günü pasport üçün ASAN-a get', style: context.text.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class NoteCard extends StatelessWidget {
  const NoteCard(this.note, {super.key, this.lines = 12});
  final Note note;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    final ink = _ink(context);
    // The first line is the title when there is more.
    final at = note.body.indexOf('\n');
    final title = at > 0 && at <= 60 ? note.body.substring(0, at).trim() : '';
    final body = title.isEmpty ? note.body : note.body.substring(at).trim();
    return Material(
      color: _paper(context, note.color),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => editNote(context, note),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 124),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title.isNotEmpty) ...[
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall!.copyWith(color: ink),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        body,
                        maxLines: lines,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium!.copyWith(color: ink),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${note.updatedAt.day} ${monthName(note.updatedAt)}',
                        style: context.text.labelSmall!.copyWith(color: ink.withValues(alpha: 0.78)),
                      ),
                    ),
                    IconButton(
                      tooltip: note.pinned ? 'Sancağı götür' : 'Sanc',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        attempt(context, () => store.change(Change.update(Section.notes, note.id, {'pinned': !note.pinned})));
                      },
                      icon: Icon(
                        note.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                        size: 18,
                        color: ink.withValues(alpha: note.pinned ? 1 : 0.55),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> editNote(BuildContext context, [Note? note]) async {
  // An empty text means the note is to be deleted.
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
  await attempt(
    context,
    () => switch (note) {
      null => store.addNote(body, color),
      _ when body.isEmpty => store.change(Change.delete(Section.notes, note.id)),
      _ => store.change(Change.update(Section.notes, note.id, {'body': body, 'color': color})),
    },
  );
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

  Future<void> _delete() async {
    if (await confirm(context, 'Bu qeyd silinsin?', 'Sil') && mounted) Navigator.pop(context, ('', _color));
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
          minLines: 5,
          maxLines: 12,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          style: context.text.bodyLarge!.copyWith(color: _ink(context)),
          decoration: InputDecoration(
            hintText: 'Yeni qeyd yaz…',
            hintStyle: context.text.bodyLarge!.copyWith(color: _ink(context).withValues(alpha: 0.7)),
            counterText: '',
            fillColor: _paper(context, _color),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Wrap(
                children: [
                  for (final MapEntry(key: id, value: (name, light, dark)) in _colors.entries)
                    Semantics(
                      selected: _color == id,
                      child: IconButton(
                        tooltip: name,
                        onPressed: () => setState(() => _color = id),
                        icon: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark ? dark : light,
                            shape: BoxShape.circle,
                            border: Border.all(color: _color == id ? context.colors.primary : context.colors.outline, width: _color == id ? 2.5 : 1),
                          ),
                          child: _color == id ? Icon(Icons.check_rounded, size: 17, color: _ink(context)) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.note != null)
              IconButton(
                tooltip: 'Qeydi sil',
                onPressed: _delete,
                icon: Icon(Icons.delete_outline_rounded, color: context.look.urgent),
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
