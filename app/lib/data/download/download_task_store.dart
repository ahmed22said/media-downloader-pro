import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/entities/download_task.dart';

/// Persistence for download tasks/history/favourites.
abstract interface class DownloadTaskStore {
  Future<List<DownloadTask>> load();
  Future<void> save(List<DownloadTask> tasks);
}

/// JSON file in the app documents directory (`download_tasks.json`).
/// Writes go to a temp file then rename, so a crash mid-write cannot
/// corrupt the history. A corrupt file is preserved as
/// `download_tasks.json.corrupt` and history starts empty rather than
/// crashing the app.
class FileDownloadTaskStore implements DownloadTaskStore {
  FileDownloadTaskStore({Future<Directory> Function()? directoryProvider})
      : _directoryProvider = directoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directoryProvider;

  Future<File> _file() async {
    final dir = await _directoryProvider();
    return File('${dir.path}/download_tasks.json');
  }

  @override
  Future<List<DownloadTask>> load() async {
    final file = await _file();
    if (!await file.exists()) return const [];
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(DownloadTask.fromJson)
          .toList();
    } catch (_) {
      try {
        await file.rename('${file.path}.corrupt');
      } catch (_) {
        // Best effort only; starting with empty history is the fallback.
      }
      return const [];
    }
  }

  @override
  Future<void> save(List<DownloadTask> tasks) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      jsonEncode(tasks.map((t) => t.toJson()).toList()),
      flush: true,
    );
    await tmp.rename(file.path);
  }
}

/// In-memory store for tests.
class InMemoryDownloadTaskStore implements DownloadTaskStore {
  InMemoryDownloadTaskStore([List<DownloadTask>? initial])
      : tasks = List.of(initial ?? const []);

  List<DownloadTask> tasks;

  @override
  Future<List<DownloadTask>> load() async => List.of(tasks);

  @override
  Future<void> save(List<DownloadTask> tasks) async {
    this.tasks = List.of(tasks);
  }
}
