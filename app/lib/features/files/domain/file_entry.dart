/// Pure-Dart domain logic for the file manager: classification, sorting,
/// searching, storage aggregation and cleanup suggestions. No Flutter or
/// plugin imports here so everything is unit-testable.
library;

/// Browsable categories. [downloads] and [all] are location/aggregate views,
/// not extension classes; [other] is the extension class for everything else.
enum FileCategory { videos, music, images, documents, downloads, all, other }

enum FileSortField { name, size, date }

const _videoExt = {
  'mp4', 'mkv', 'webm', 'mov', 'avi', '3gp', 'm4v', 'ts', 'flv', 'wmv',
  'mpeg', 'mpg',
};
const _audioExt = {
  'mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus', 'wma', 'amr', 'mid',
  'midi',
};
const _imageExt = {
  'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif', 'svg', 'avif',
  'tiff', 'tif',
};
const _docExt = {
  'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'md', 'rtf',
  'odt', 'ods', 'odp', 'csv', 'epub', 'mobi', 'json', 'xml', 'html', 'htm',
  'log',
};

String extensionOf(String path) {
  final name = path.split('/').last.split('\\').last;
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

String baseNameOf(String path) =>
    path.replaceAll('\\', '/').split('/').where((s) => s.isNotEmpty).lastOrNull ??
    path;

/// Extension-based classification. Directories classify as [FileCategory.other].
FileCategory categoryForPath(String path) {
  final ext = extensionOf(path);
  if (_videoExt.contains(ext)) return FileCategory.videos;
  if (_audioExt.contains(ext)) return FileCategory.music;
  if (_imageExt.contains(ext)) return FileCategory.images;
  if (_docExt.contains(ext)) return FileCategory.documents;
  return FileCategory.other;
}

bool isMediaCategory(FileCategory c) =>
    c == FileCategory.videos || c == FileCategory.music || c == FileCategory.images;

const _mime = <String, String>{
  'mp4': 'video/mp4', 'mkv': 'video/x-matroska', 'webm': 'video/webm',
  'mov': 'video/quicktime', 'avi': 'video/x-msvideo', '3gp': 'video/3gpp',
  'm4v': 'video/x-m4v', 'ts': 'video/mp2t', 'flv': 'video/x-flv',
  'wmv': 'video/x-ms-wmv', 'mpeg': 'video/mpeg', 'mpg': 'video/mpeg',
  'mp3': 'audio/mpeg', 'm4a': 'audio/mp4', 'aac': 'audio/aac',
  'wav': 'audio/wav', 'flac': 'audio/flac', 'ogg': 'audio/ogg',
  'opus': 'audio/opus', 'wma': 'audio/x-ms-wma', 'amr': 'audio/amr',
  'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png',
  'gif': 'image/gif', 'webp': 'image/webp', 'bmp': 'image/bmp',
  'heic': 'image/heic', 'heif': 'image/heif', 'svg': 'image/svg+xml',
  'avif': 'image/avif', 'tiff': 'image/tiff', 'tif': 'image/tiff',
  'pdf': 'application/pdf', 'doc': 'application/msword',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'txt': 'text/plain', 'md': 'text/markdown', 'csv': 'text/csv',
  'json': 'application/json', 'xml': 'application/xml', 'html': 'text/html',
  'epub': 'application/epub+zip', 'zip': 'application/zip',
  'rar': 'application/vnd.rar', '7z': 'application/x-7z-compressed',
  'apk': 'application/vnd.android.package-archive',
};

String mimeForPath(String path) =>
    _mime[extensionOf(path)] ?? 'application/octet-stream';

/// One file or folder as shown in the UI. Immutable snapshot; re-scan after
/// mutations instead of mutating entries.
class FileEntry {
  const FileEntry({
    required this.path,
    required this.name,
    required this.isDirectory,
    required this.size,
    required this.modified,
    this.fromMediaStore = false,
  });

  final String path;
  final String name;
  final bool isDirectory;

  /// Bytes. 0 for directories (folder sizes are not computed recursively in
  /// listings — that would be slow and misleading under scoped storage).
  final int size;
  final DateTime modified;

  /// True when discovered via MediaStore rather than a filesystem scan.
  /// Such files may live outside app-writable storage; write operations on
  /// them can fail under scoped storage and callers must surface that.
  final bool fromMediaStore;

  FileCategory get category =>
      isDirectory ? FileCategory.other : categoryForPath(path);
  String get extension => extensionOf(path);
  String get mimeType => mimeForPath(path);
  bool get isMedia => isMediaCategory(category);
  bool get isTempPart => name.toLowerCase().endsWith('.part');

  @override
  bool operator ==(Object other) => other is FileEntry && other.path == path;
  @override
  int get hashCode => path.hashCode;
  @override
  String toString() => 'FileEntry($path, $size)';
}

/// Sorts a copy of [entries]; directories always come first, then the chosen
/// field. Name comparison is case-insensitive.
List<FileEntry> sortEntries(
  List<FileEntry> entries,
  FileSortField field, {
  bool ascending = true,
}) {
  final out = [...entries];
  int cmp(FileEntry a, FileEntry b) {
    if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
    final int r = switch (field) {
      FileSortField.name =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      FileSortField.size => a.size.compareTo(b.size),
      FileSortField.date => a.modified.compareTo(b.modified),
    };
    if (r != 0) return ascending ? r : -r;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  out.sort(cmp);
  return out;
}

/// Case-insensitive substring search on the file name.
List<FileEntry> searchEntries(List<FileEntry> entries, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return entries;
  return entries.where((e) => e.name.toLowerCase().contains(q)).toList();
}

/// Files belonging to [category]. [downloadsDir] is required for the
/// downloads view (files under that directory, recursively).
List<FileEntry> filterByCategory(
  List<FileEntry> files,
  FileCategory category, {
  String? downloadsDir,
}) {
  final onlyFiles = files.where((e) => !e.isDirectory);
  return switch (category) {
    FileCategory.all => onlyFiles.toList(),
    FileCategory.downloads => downloadsDir == null
        ? const []
        : onlyFiles
            .where((e) => _isUnder(e.path, downloadsDir))
            .toList(),
    _ => onlyFiles.where((e) => e.category == category).toList(),
  };
}

bool _isUnder(String path, String dir) {
  final p = path.replaceAll('\\', '/');
  var d = dir.replaceAll('\\', '/');
  if (!d.endsWith('/')) d = '$d/';
  return p.startsWith(d);
}

class CategoryStats {
  const CategoryStats(this.count, this.bytes);
  final int count;
  final int bytes;
}

/// Total count/bytes per extension category (videos/music/images/documents/
/// other). Directories are ignored.
Map<FileCategory, CategoryStats> aggregateByCategory(List<FileEntry> files) {
  final counts = <FileCategory, int>{};
  final bytes = <FileCategory, int>{};
  for (final f in files) {
    if (f.isDirectory) continue;
    counts[f.category] = (counts[f.category] ?? 0) + 1;
    bytes[f.category] = (bytes[f.category] ?? 0) + f.size;
  }
  return {
    for (final c in [
      FileCategory.videos,
      FileCategory.music,
      FileCategory.images,
      FileCategory.documents,
      FileCategory.other,
    ])
      c: CategoryStats(counts[c] ?? 0, bytes[c] ?? 0),
  };
}

List<FileEntry> largestFiles(List<FileEntry> files, {int limit = 20}) =>
    sortEntries(files.where((e) => !e.isDirectory).toList(),
            FileSortField.size, ascending: false)
        .take(limit)
        .toList();

/// Groups of files that *might* be duplicates (same non-zero size).
/// Callers must confirm by hashing before calling them duplicates.
Map<int, List<FileEntry>> duplicateCandidates(List<FileEntry> files) {
  final bySize = <int, List<FileEntry>>{};
  for (final f in files) {
    if (f.isDirectory || f.size <= 0) continue;
    (bySize[f.size] ??= []).add(f);
  }
  bySize.removeWhere((_, g) => g.length < 2);
  return bySize;
}

class DuplicateGroup {
  const DuplicateGroup({required this.hash, required this.files});
  final String hash;
  final List<FileEntry> files;
  int get sizeEach => files.first.size;

  /// Bytes reclaimable by keeping one copy.
  int get wastedBytes => sizeEach * (files.length - 1);
}

enum CleanupKind { largeFiles, oldDownloads, tempFiles, emptyFolders, duplicates }

class CleanupSuggestion {
  const CleanupSuggestion(this.kind, this.entries);
  final CleanupKind kind;
  final List<FileEntry> entries;
  int get totalBytes => entries.fold(0, (s, e) => s + e.size);
}

/// Real, computed cleanup suggestions over a scanned file list.
/// [emptyFolders] must be supplied by the scanner (folders with no children).
List<CleanupSuggestion> cleanupSuggestions(
  List<FileEntry> files, {
  required String downloadsDir,
  List<FileEntry> emptyFolders = const [],
  DateTime? now,
  int largeThresholdBytes = 100 * 1024 * 1024,
  Duration oldDownloadAge = const Duration(days: 90),
}) {
  final ref = now ?? DateTime.now();
  final onlyFiles = files.where((e) => !e.isDirectory).toList();
  final suggestions = <CleanupSuggestion>[];

  final large = sortEntries(
    onlyFiles.where((e) => e.size >= largeThresholdBytes).toList(),
    FileSortField.size,
    ascending: false,
  );
  if (large.isNotEmpty) {
    suggestions.add(CleanupSuggestion(CleanupKind.largeFiles, large));
  }

  final old = onlyFiles
      .where((e) =>
          _isUnder(e.path, downloadsDir) &&
          ref.difference(e.modified) > oldDownloadAge)
      .toList();
  if (old.isNotEmpty) {
    suggestions.add(CleanupSuggestion(CleanupKind.oldDownloads, old));
  }

  final temp = onlyFiles.where((e) => e.isTempPart).toList();
  if (temp.isNotEmpty) {
    suggestions.add(CleanupSuggestion(CleanupKind.tempFiles, temp));
  }

  if (emptyFolders.isNotEmpty) {
    suggestions.add(CleanupSuggestion(CleanupKind.emptyFolders, emptyFolders));
  }
  return suggestions;
}
