import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Keeps JSON on the phone, so the app opens and works without internet.
abstract class LocalStore {
  Object? read(String key);
  void write(String key, Object? value);

  /// Removes every key that starts with [prefix].
  void clear(String prefix);
}

class MemoryStore implements LocalStore {
  final _text = <String, String>{};
  @override
  Object? read(String key) => _text[key] == null ? null : jsonDecode(_text[key]!);
  @override
  void write(String key, Object? value) => _text[key] = jsonEncode(value);
  @override
  void clear(String prefix) => _text.removeWhere((key, _) => key.startsWith(prefix));
}

/// One file per key in the app's private folder.
class FileStore implements LocalStore {
  FileStore(this._folder) {
    _folder.createSync(recursive: true);
  }
  final Directory _folder;

  /// Writes happen one after another, so an older text can't land on top of a newer one.
  Future<void> _writing = Future.value();

  /// Ends when everything written so far is on the disk.
  Future<void> get written => _writing;

  File _file(String key) => File('${_folder.path}/${Uri.encodeComponent(key)}.json');

  /// What the disk doesn't have yet (null: deleted), so reading right after writing gives the new value.
  final Map<String, String?> _fresh = {};

  @override
  Object? read(String key) {
    if (_fresh.containsKey(key)) {
      final text = _fresh[key];
      return text == null ? null : jsonDecode(text);
    }
    try {
      return jsonDecode(_file(key).readAsStringSync());
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  @override
  void write(String key, Object? value) {
    final text = jsonEncode(value);
    _fresh[key] = text;
    _queue(() async {
      // Renamed when complete: closing the app halfway leaves the old file whole.
      final part = File('${_file(key).path}.part');
      await part.writeAsString(text, flush: true);
      await part.rename(_file(key).path);
      if (identical(_fresh[key], text)) _fresh.remove(key);
    });
  }

  @override
  void clear(String prefix) {
    final names = _names().where((name) => name.endsWith('.json')).map((name) => name.substring(0, name.length - 5));
    for (final key in {..._fresh.keys, ...names}) {
      if (key.startsWith(prefix)) _fresh[key] = null;
    }
    _queue(() async {
      for (final name in _names()) {
        if (name.startsWith(prefix)) await File('${_folder.path}/${Uri.encodeComponent(name)}').delete();
      }
      _fresh.removeWhere((key, text) => text == null && key.startsWith(prefix));
    });
  }

  List<String> _names() => [for (final file in _folder.listSync().whereType<File>()) Uri.decodeComponent(file.path.split('/').last)];

  void _queue(Future<void> Function() task) {
    _writing = _writing.then((_) => task()).catchError((Object e) {
      debugPrint('Not kept on the phone: $e');
    });
  }
}
