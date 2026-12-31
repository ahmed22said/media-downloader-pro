import 'dart:io';

/// Safe on-disk file naming for downloads: strips path separators and
/// characters illegal on Android/FAT filesystems, caps length, guarantees
/// an extension, and de-duplicates against existing files.
class FileNameSanitizer {
  FileNameSanitizer._();

  static const int maxBaseLength = 80;

  static final RegExp _illegal = RegExp(r'[\\/:*?"<>|\x00-\x1f]');
  static final RegExp _whitespace = RegExp(r'\s+');
  static final RegExp _leadingDots = RegExp(r'^\.+');

  /// Returns a safe file name like `My Video Title.mp4`.
  ///
  /// [extension] is used when [title] has no usable extension of its own
  /// (or always, when [forceExtension] is true — the download engine forces
  /// the format's container so a title ending in `.txt` can't mislabel an
  /// MP4).
  static String sanitize(
    String title, {
    String? extension,
    bool forceExtension = false,
  }) {
    var name = title.replaceAll(_illegal, ' ').replaceAll(_whitespace, ' ').trim();
    name = name.replaceAll(_leadingDots, '').trim();

    String? ext = _cleanExtension(extension);
    final dot = name.lastIndexOf('.');
    if (dot > 0) {
      final existing = _cleanExtension(name.substring(dot + 1));
      if (existing != null && !forceExtension) {
        ext = existing;
        name = name.substring(0, dot).trim();
      } else if (forceExtension) {
        name = name.substring(0, dot).trim();
      }
    }
    if (name.isEmpty) name = 'download';
    if (name.length > maxBaseLength) {
      name = name.substring(0, maxBaseLength).trim();
    }
    return ext == null ? name : '$name.$ext';
  }

  static String? _cleanExtension(String? ext) {
    if (ext == null) return null;
    final cleaned = ext.trim().toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    if (!RegExp(r'^[a-z0-9]{1,8}$').hasMatch(cleaned)) return null;
    return cleaned;
  }

  /// Picks a non-colliding path inside [directory] for [fileName],
  /// appending ` (1)`, ` (2)`, … as needed. Also avoids colliding with an
  /// in-progress `<name>.part` file.
  static Future<String> dedupePath(Directory directory, String fileName) async {
    final dot = fileName.lastIndexOf('.');
    final base = dot > 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot > 0 ? fileName.substring(dot) : '';
    var candidate = '${directory.path}/$fileName';
    var counter = 1;
    while (await File(candidate).exists() ||
        await File('$candidate.part').exists()) {
      candidate = '${directory.path}/$base ($counter)$ext';
      counter++;
    }
    return candidate;
  }
}
