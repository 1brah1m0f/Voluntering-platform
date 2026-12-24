import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/documents.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'cv_page.dart';

/// Where the person keeps what every application asks for, and takes it all at once.
class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key, this.about});

  /// The opening the documents are taken for: all are chosen, with the letter written for it.
  final Opportunity? about;

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  late final Store _store = StoreScope.read(context);
  late final _chosen = <String>{
    if (widget.about != null)
      for (final d in _store.shelf.all)
        // The letter for this opening goes instead of the others.
        if (d.kind != DocKind.letter || _letter == null) d.name,
  };
  late bool _withLetter = _letter != null;
  bool _busy = false;

  String? get _letter => switch (_store.letter(widget.about?.id ?? '')?.content.trim()) {
    final String text when text.isNotEmpty => text,
    _ => null,
  };

  Future<void> _run(Future<void> Function() task, String failed) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } on Exception catch (e) {
      debugPrint('$e');
      if (mounted) showMessage(context, failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _put(DocKind kind, String name, Uint8List bytes) {
    if (bytes.length > Shelf.maxBytes) return showMessage(context, 'Fayl çox böyükdür (maksimum 25 MB).');
    final doc = _store.shelve((shelf) => shelf.add(kind, name, bytes));
    setState(() => _chosen.add(doc.name));
    showMessage(context, '${kind.label} saxlanıldı');
  }

  Future<void> _add(DocKind kind) async {
    final profile = _store.profile;
    final letters = [
      if (kind == DocKind.letter)
        for (final o in _store.opportunities)
          if (_store.letter(o.id)?.content.trim().isNotEmpty ?? false) o,
    ];
    Widget option(BuildContext context, IconData icon, String title, String value, [String? text]) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(icon, color: context.colors.primary),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
      subtitle: text == null ? null : Text(text, style: context.text.bodySmall),
      onTap: () => Navigator.pop(context, value),
    );
    final how = await showModalBottomSheet<String>(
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
            child: Text(kind.label, style: context.text.titleLarge),
          ),
          option(context, Icons.upload_file_rounded, 'Fayl seç', 'file', 'PDF, Word və ya şəkil'),
          option(context, Icons.photo_camera_outlined, 'Şəklini çək', 'camera'),
          option(context, Icons.photo_library_outlined, 'Qalereyadan seç', 'gallery'),
          if (kind == DocKind.cv && profile != null) option(context, Icons.auto_awesome_rounded, 'Profilimdən hazırla', 'cv', 'Yazdıqlarından PDF CV yığılır'),
          for (final o in letters.take(6)) option(context, Icons.edit_note_rounded, 'Yazdığım məktub', o.id, o.title),
        ],
      ),
    );
    if (how == null || !mounted) return;
    await _run(() async {
      switch (how) {
        case 'file':
          final file = await openFile(
            acceptedTypeGroups: const [
              XTypeGroup(
                label: 'PDF, Word, şəkil',
                extensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png'],
                mimeTypes: [
                  'application/pdf', 'image/*', 'application/msword', //
                  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
                ],
              ),
            ],
          );
          if (file != null && mounted) {
            final bytes = await file.readAsBytes();
            if (mounted) _put(kind, file.name, bytes);
          }
        case 'camera' || 'gallery':
          // Large enough to read a passport, small enough for a form.
          final picked = await ImagePicker().pickImage(
            source: how == 'camera' ? ImageSource.camera : ImageSource.gallery,
            maxWidth: 2400,
            maxHeight: 2400,
            imageQuality: 88,
          );
          if (picked != null && mounted) {
            final bytes = await picked.readAsBytes();
            if (mounted) _put(kind, '${kind.label}.jpg', bytes);
          }
        case 'cv':
          final bytes = await cvPdf(profile!, cvParts(profile, _store.opportunities.where((o) => _store.saved[o.id]?.status == 'accepted').toList()));
          if (mounted) _put(kind, cvName(profile), bytes);
        default:
          final bytes = await letterPdf(_store.letter(how)!.content);
          if (mounted) _put(kind, 'Motivasiya məktubu.pdf', bytes);
      }
    }, 'Fayl əlavə olunmadı. Yenidən cəhd et.');
  }

  Future<void> _take() => _run(() async {
    final files = [
      for (final d in _store.shelf.all)
        if (_chosen.contains(d.name)) XFile(d.path),
      if (_withLetter && _letter != null) XFile.fromData(await letterPdf(_letter!), mimeType: 'application/pdf'),
    ];
    await SharePlus.instance.share(
      ShareParams(
        files: files,
        fileNameOverrides: [
          for (final d in _store.shelf.all)
            if (_chosen.contains(d.name)) d.name,
          if (_withLetter && _letter != null) 'Motivation letter.pdf',
        ],
      ),
    );
  }, 'Sənədlər göndərilmədi. Yenidən cəhd et.');

  Future<void> _open(Doc d) async {
    if (d.picture) {
      return openPage<void>(
        context,
        Scaffold(
          appBar: AppBar(title: Text(d.name)),
          body: InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.file(File(d.path), semanticLabel: d.kind.label)),
          ),
        ),
      );
    }
    if (!await _store.phone.view(d.name) && mounted) showMessage(context, 'Bu faylı aça bilən tətbiq tapılmadı.');
  }

  Future<void> _more(Doc d, String action) async {
    switch (action) {
      case 'open':
        await _open(d);
      case 'share':
        await _run(() => SharePlus.instance.share(ShareParams(files: [XFile(d.path)], fileNameOverrides: [d.name])), 'Göndərilmədi. Yenidən cəhd et.');
      case 'rename':
        final dot = d.name.lastIndexOf('.');
        final name = await askText(context, title: 'Faylın adı', label: 'Ad', text: dot < 0 ? d.name : d.name.substring(0, dot), action: 'Saxla', max: 60);
        if (name == null || !mounted) return;
        _store.shelve((shelf) => shelf.rename(d, name));
        setState(() => _chosen.remove(d.name));
      case 'delete':
        if (!await confirm(context, '“${d.name}” telefondan silinsin?', 'Sil') || !mounted) return;
        _store.shelve((shelf) => shelf.remove(d));
        setState(() => _chosen.remove(d.name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = StoreScope.of(context).shelf.all;
    final count = all.where((d) => _chosen.contains(d.name)).length + (_withLetter && _letter != null ? 1 : 0);
    final about = widget.about;
    return Scaffold(
      appBar: AppBar(title: Text(about == null ? 'Sənədlərim' : 'Sənədləri götür')),
      body: PageList(
        children: [
          if (about != null) ...[
            Text(about.title, style: context.text.titleLarge),
            const SizedBox(height: 6),
            Text('Lazım olmayanın işarəsini götür, qalanını birdən apar.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          ] else if (all.isEmpty) ...[
            Text('Hər müraciətdə eyni sənədləri axtarma', style: context.text.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Bir dəfə bura qoy. Müraciət edəndə lazım olanları seçib hamısını birdən götür.',
              style: context.text.bodyMedium!.copyWith(color: context.look.muted),
            ),
          ],
          SizedBox(height: about != null || all.isEmpty ? 18 : 0),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (_letter != null)
                  CheckboxListTile(
                    contentPadding: const EdgeInsets.only(left: 6, right: 16),
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _withLetter,
                    title: Text('Bu fürsət üçün yazdığın məktub', style: context.text.titleSmall),
                    subtitle: Text('PDF kimi əlavə olunur', style: context.text.bodySmall),
                    onChanged: (on) => setState(() => _withLetter = on!),
                  ),
                for (final (i, kind) in DocKind.values.indexed) ...[
                  if (i > 0 || _letter != null) const Divider(indent: 16),
                  for (final d in all.where((d) => d.kind == kind)) _row(d),
                  if (kind == DocKind.other || !all.any((d) => d.kind == kind))
                    ListTile(
                      contentPadding: const EdgeInsets.only(left: 18, right: 14),
                      leading: Icon(kind.icon, color: context.look.muted),
                      title: Text(kind.label, style: context.text.titleSmall!.copyWith(color: context.look.muted)),
                      trailing: Icon(Icons.add_rounded, color: context.colors.primary, semanticLabel: 'Əlavə et'),
                      onTap: _busy ? null : () => _add(kind),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Notice('Fayllar yalnız bu telefonda qalır, serverə getmir. App-i silsən, onlar da silinir.', icon: Icons.lock_outline_rounded),
          if (all.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Notice(
              'Saytdakı forma fayl istəyəndə də əlinin altındadır: fayl seçicinin menyusunda “Openly” qovluğunu aç.',
              icon: Icons.folder_open_rounded,
            ),
          ],
        ],
      ),
      bottomNavigationBar: all.isEmpty && _letter == null
          ? null
          : Material(
              color: context.look.card,
              shape: Border(top: BorderSide(color: context.look.line)),
              child: SafeArea(
                minimum: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(sideMargin(context), 10, sideMargin(context), 0),
                  child: FilledButton.icon(
                    onPressed: count == 0 || _busy ? null : _take,
                    icon: const Icon(Icons.ios_share_rounded, size: 20),
                    label: Text(count == 0 ? 'Götürmək üçün seç' : '$count sənədi götür'),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _row(Doc d) => Row(
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Checkbox(
          value: _chosen.contains(d.name),
          semanticLabel: 'Götür: ${d.name}',
          onChanged: (on) => setState(() => on! ? _chosen.add(d.name) : _chosen.remove(d.name)),
        ),
      ),
      Expanded(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(d.kind.label, style: context.text.titleSmall),
          subtitle: Text('${d.name}, ${d.sizeText}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
          onTap: () => _open(d),
        ),
      ),
      PopupMenuButton<String>(
        tooltip: 'Əməliyyatlar: ${d.name}',
        onSelected: (action) => _more(d, action),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'open', child: Text('Aç')),
          PopupMenuItem(value: 'share', child: Text('Tək göndər')),
          PopupMenuItem(value: 'rename', child: Text('Adını dəyiş')),
          PopupMenuItem(value: 'delete', child: Text('Sil')),
        ],
      ),
      const SizedBox(width: 2),
    ],
  );
}
