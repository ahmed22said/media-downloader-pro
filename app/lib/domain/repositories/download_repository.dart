import '../entities/download_task.dart';
import '../entities/media_info.dart';

abstract class DownloadRepository {
  /// Emits the full task list (newest first) on every change, starting
  /// with the current list.
  Stream<List<DownloadTask>> watchTasks();

  /// Queues [format] for download. [allowMetered] marks the user's explicit
  /// "download anyway" on mobile data while the Wi-Fi-only setting is on.
  Future<void> enqueue(
    MediaInfo info,
    MediaFormat format, {
    bool allowMetered = false,
  });
  Future<void> pause(String id);
  Future<void> resume(String id);
  Future<void> cancel(String id);
  Future<void> retry(String id);
  Future<void> delete(String id, {bool deleteFile = false});
  Future<void> toggleFavorite(String id);
}
