import 'dart:async';

/// Without the app's fonts: the contrast check needs the solid letters of the test font.
Future<void> testExecutable(FutureOr<void> Function() testMain) async => testMain();
