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

  @override
  Object? read(String key) {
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
    _queue(() async {
      // Renamed when complete: closing the app halfway leaves the old file whole.
      final part = File('${_file(key).path}.part');
      await part.writeAsString(text, flush: true);
      await part.rename(_file(key).path);
    });
  }

  @override
  void clear(String prefix) => _queue(() async {
    for (final file in _folder.listSync().whereType<File>()) {
      if (Uri.decodeComponent(file.path.split('/').last).startsWith(prefix)) await file.delete();
    }
  });

  void _queue(Future<void> Function() task) {
    _writing = _writing.then((_) => task()).catchError((Object e) {
      debugPrint('Not kept on the phone: $e');
    });
  }
}
