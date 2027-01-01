import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Records why the app failed to start, in the app's own storage.
///
/// A crash on launch is otherwise invisible: the app closes before anyone can
/// read anything. This keeps the last failure where the app itself can show it
/// back, so it can be read off the phone instead of guessed at.
Future<void> recordStartupError(String message, StackTrace? stack) async {
  debugPrint('startup error: $message');
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/startup_error.log');
    final entry =
        '${DateTime.now().toIso8601String()}\n$message\n${stack ?? ''}\n\n';
    await file.writeAsString(entry, mode: FileMode.append, flush: true);
  } catch (_) {
    // Nothing to do: the point is to help, never to cause another failure.
  }
}

/// Last recorded startup failure, or null when there is none.
Future<String?> readLastStartupError() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/startup_error.log');
    if (!await file.exists()) return null;
    final text = await file.readAsString();
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    // Only the most recent entry: the older ones are history.
    final blocks = trimmed.split('\n\n');
    return blocks.isEmpty ? trimmed : blocks.last.trim();
  } catch (_) {
    return null;
  }
}

/// Clears the log once the app has started normally again.
Future<void> clearStartupErrors() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/startup_error.log');
    if (await file.exists()) await file.delete();
  } catch (_) {}
}
