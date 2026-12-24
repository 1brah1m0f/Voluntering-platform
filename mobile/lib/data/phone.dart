import 'package:flutter/services.dart';

/// What only the phone itself can do; MainActivity.kt is the other end.
class Phone {
  const Phone();
  static const _channel = MethodChannel('openly');

  /// Looks for new openings a few times a day, also while the app is closed. Null stops it.
  Future<void> watch(Map<String, Object>? settings) => _channel.invokeMethod('watch', settings);

  /// [open] gets the id of the opening whose notification was tapped, or "new" for several.
  Future<void> start(void Function(String id) open) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') open(call.arguments as String);
    });
    if (await _channel.invokeMethod<String>('opening') case final id?) open(id);
  }

  /// The file chooser shows the folder only while there is something in it.
  Future<void> documentsChanged() => _channel.invokeMethod('documentsChanged');

  /// Opens a document in the app made for it; false when the phone has none.
  Future<bool> view(String name) async => await _channel.invokeMethod<bool>('view', name) ?? false;
}
