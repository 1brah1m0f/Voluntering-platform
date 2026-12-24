import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show IconData, Icons;

import 'local.dart';

enum DocKind {
  cv('CV', Icons.badge_outlined),
  letter('Motivasiya məktubu', Icons.edit_note_rounded),
  passport('Pasport', Icons.public_rounded),
  photo('Şəkil', Icons.portrait_rounded),
  diploma('Diplom və ya transkript', Icons.school_outlined),
  language('Dil sertifikatı', Icons.translate_rounded),
  recommendation('Tövsiyə məktubu', Icons.recommend_outlined),
  other('Digər', Icons.attach_file_rounded);

  const DocKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Doc {
  const Doc(this.name, this.kind, this.path, this.size);

  /// Of the file, also shown in the phone's file chooser.
  final String name;
  final DocKind kind;
  final String path;
  final int size;

  bool get picture => const {'jpg', 'jpeg', 'png', 'webp'}.contains(name.split('.').last.toLowerCase());
  String get sizeText => size < 1024 * 1024 ? '${(size / 1024).ceil()} KB' : '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// CV, letters, passport and the rest, ready to be taken for an application. The files are only on
/// this phone, in the app's private folder; they are never sent to the server.
class Shelf {
  Shelf(this._folder, this._local);
  final Directory _folder;
  final LocalStore _local;
  static const _key = 'phone/documents';
  static const maxBytes = 25 * 1024 * 1024;

  /// Kept here as well, because the phone writes a little later than it is asked to.
  late Map<String, String> _kinds = switch (_local.read(_key)) {
    final Map<dynamic, dynamic> m => m.cast<String, String>(),
    _ => {},
  };
  void _keep(Map<String, String> kinds) => _local.write(_key, _kinds = kinds);

  /// By kind, in the order of [DocKind].
  List<Doc> get all {
    if (!_folder.existsSync()) return const [];
    return [
      for (final f in _folder.listSync().whereType<File>())
        if (f.uri.pathSegments.last case final name) Doc(name, DocKind.values.asNameMap()[_kinds[name]] ?? DocKind.other, f.path, f.lengthSync()),
    ]..sort((a, b) => a.kind != b.kind ? a.kind.index - b.kind.index : a.name.compareTo(b.name));
  }

  Doc add(DocKind kind, String name, Uint8List bytes) {
    _folder.createSync(recursive: true);
    final free = _free(name);
    final file = File('${_folder.path}/$free')..writeAsBytesSync(bytes, flush: true);
    _keep({..._kinds, free: kind.name});
    return Doc(free, kind, file.path, bytes.length);
  }

  void remove(Doc doc) {
    File(doc.path).deleteSync();
    _keep({..._kinds}..remove(doc.name));
  }

  /// Keeps the ending of the file, whatever is typed.
  void rename(Doc doc, String name) {
    final dot = doc.name.lastIndexOf('.');
    final ending = dot < 0 ? '' : doc.name.substring(dot);
    final wanted = name.toLowerCase().endsWith(ending.toLowerCase()) ? name : '$name$ending';
    if (wanted == doc.name) return;
    final free = _free(wanted);
    File(doc.path).renameSync('${_folder.path}/$free');
    _keep({..._kinds, free: doc.kind.name}..remove(doc.name));
  }

  /// A name files can have, that no other document has: "CV.pdf", "CV 2.pdf".
  String _free(String name) {
    final clean = name.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1f]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim().replaceFirst(RegExp(r'^[. ]+'), '');
    final dot = clean.lastIndexOf('.');
    final ending = dot > 0 && clean.length - dot <= 6 ? clean.substring(dot) : '';
    var base = clean.substring(0, clean.length - ending.length).trim();
    if (base.isEmpty) base = 'Sənəd';
    if (base.length > 60) base = base.substring(0, 60).trim();
    var free = '$base$ending';
    for (var n = 2; File('${_folder.path}/$free').existsSync(); n++) {
      free = '$base $n$ending';
    }
    return free;
  }
}
