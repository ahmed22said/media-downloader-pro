import 'package:photo_manager/photo_manager.dart';

import '../domain/file_entry.dart';

enum MediaPermission { granted, limited, denied }

/// MediaStore access via photo_manager: device-wide videos/images/audio
/// that Android exposes to apps holding READ_MEDIA_VIDEO / READ_MEDIA_IMAGES
/// / READ_MEDIA_AUDIO (Android 13+; READ_EXTERNAL_STORAGE on older versions).
///
/// Honest limits: without the user's grant this returns nothing; with a
/// "limited"/selected-photos grant (Android 14+) only the selected items are
/// visible. Files found here may not be writable/deletable by this app under
/// scoped storage — operations on them can fail and the UI reports that.
class MediaStoreService {
  /// Requests permission (system dialog). Call from a user action, not on
  /// screen load.
  Future<MediaPermission> requestPermission() async {
    final state = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.all, // image+video+audio
          mediaLocation: false,
        ),
      ),
    );
    return _map(state);
  }

  /// Current permission without prompting.
  Future<MediaPermission> currentPermission() async {
    final state = await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.all, // image+video+audio
          mediaLocation: false,
        ),
      ),
    );
    return _map(state);
  }

  MediaPermission _map(PermissionState state) => switch (state) {
        PermissionState.authorized => MediaPermission.granted,
        PermissionState.limited => MediaPermission.limited,
        _ => MediaPermission.denied,
      };

  /// Opens the system settings page for this app (for the denied state).
  Future<void> openSettings() => PhotoManager.openSetting();

  RequestType _typeFor(FileCategory category) => switch (category) {
        FileCategory.videos => RequestType.video,
        FileCategory.music => RequestType.audio,
        FileCategory.images => RequestType.image,
        _ => RequestType.common,
      };

  /// Up to [limit] most recent MediaStore items of [category], as real
  /// files. Assets whose file cannot be resolved are skipped.
  Future<List<FileEntry>> fetchCategory(
    FileCategory category, {
    int limit = 500,
  }) async {
    final paths = await PhotoManager.getAssetPathList(
      type: _typeFor(category),
      onlyAll: true,
    );
    if (paths.isEmpty) return const [];
    final assets = await paths.first.getAssetListPaged(page: 0, size: limit);
    final out = <FileEntry>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file == null) continue;
      int size;
      DateTime modified;
      try {
        final stat = await file.stat();
        size = stat.size;
        modified = stat.modified;
      } catch (_) {
        continue;
      }
      out.add(FileEntry(
        path: file.path,
        name: asset.title?.isNotEmpty == true
            ? asset.title!
            : baseNameOf(file.path),
        isDirectory: false,
        size: size,
        modified: modified,
        fromMediaStore: true,
      ));
    }
    return out;
  }
}
