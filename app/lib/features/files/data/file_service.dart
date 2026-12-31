import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/file_entry.dart';

/// A browsable root directory the app can actually access.
///
/// Honest scoped-storage note: on Android 10+ a normal app can freely read/
/// write only its own app-specific directories (internal documents and
/// `Android/data/<pkg>/...` on external storage) plus media it can see via
/// MediaStore with the user's permission. It cannot browse the whole
/// filesystem (e.g. other apps' folders or arbitrary paths) without the
/// restricted MANAGE_EXTERNAL_STORAGE permission, which this app does not
/// request. Roots below reflect exactly that.
class StorageRoot {
  const StorageRoot({required this.id, required this.path});
  final String id; // 'downloads' | 'documents' | 'external'
  final String path;
}

class FileService {
  FileService({Directory? documentsOverride})
      : _documentsOverride = documentsOverride;

  final Directory? _documentsOverride;
  Directory? _docs;

  static const maxScanEntries = 20000;
  static const safeDirName = '.safe_folder';

  Future<Directory> documentsDir() async =>
      _docs ??= _documentsOverride ?? await getApplicationDocumentsDirectory();

  /// `<app documents>/downloads` — same folder the download engine writes to.
  Future<Directory> downloadsDir() async {
    final dir = Directory('${(await documentsDir()).path}/downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> safeDir() async {
    final dir = Directory('${(await documentsDir()).path}/$safeDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<List<StorageRoot>> roots() async {
    final out = <StorageRoot>[];
    final seen = <String>{};
    void add(String id, String path) {
      if (seen.add(path)) out.add(StorageRoot(id: id, path: path));
    }

    add('downloads', (await downloadsDir()).path);
    add('documents', (await documentsDir()).path);
    try {
      final external = await getExternalStorageDirectories();
      for (final d in external ?? const <Directory>[]) {
        add('external', d.path);
      }
    } catch (_) {
      // No external storage (e.g. iOS/desktop/tests): app dirs still work.
    }
    return out;
  }

  Future<FileEntry?> entryFor(FileSystemEntity entity) async {
    try {
      final stat = await entity.stat();
      if (stat.type == FileSystemEntityType.notFound) return null;
      final isDir = stat.type == FileSystemEntityType.directory;
      return FileEntry(
        path: entity.path,
        name: baseNameOf(entity.path),
        isDirectory: isDir,
        size: isDir ? 0 : stat.size,
        modified: stat.modified,
      );
    } catch (_) {
      return null;
    }
  }

  /// Immediate children of [dirPath]. Throws [FileSystemException] if the
  /// directory cannot be read (caller shows an honest error).
  Future<List<FileEntry>> listDirectory(String dirPath) async {
    final entries = <FileEntry>[];
    await for (final entity
        in Directory(dirPath).list(followLinks: false)) {
      if (baseNameOf(entity.path) == safeDirName) continue;
      final e = await entryFor(entity);
      if (e != null) entries.add(e);
    }
    return entries;
  }

  /// Recursive scan of all roots (safe folder excluded, duplicates by path
  /// removed, capped at [maxScanEntries]). Unreadable subtrees are skipped.
  Future<List<FileEntry>> scanAll() async {
    final byPath = <String, FileEntry>{};
    for (final root in await roots()) {
      if (root.id == 'downloads') continue; // covered by documents root
      await _scanInto(Directory(root.path), byPath);
      if (byPath.length >= maxScanEntries) break;
    }
    return byPath.values.toList();
  }

  Future<void> _scanInto(
      Directory dir, Map<String, FileEntry> byPath) async {
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (byPath.length >= maxScanEntries) return;
        if (baseNameOf(entity.path) == safeDirName) continue;
        final e = await entryFor(entity);
        if (e == null) continue;
        byPath[e.path] = e;
        if (e.isDirectory) await _scanInto(Directory(e.path), byPath);
      }
    } catch (_) {
      // Permission/IO error on a subtree: skip it, keep the rest honest.
    }
  }

  /// Folders (from a scan) that contain nothing at all.
  Future<List<FileEntry>> emptyFolders(List<FileEntry> scanned) async {
    final out = <FileEntry>[];
    for (final e in scanned.where((e) => e.isDirectory)) {
      try {
        if (await Directory(e.path).list(followLinks: false).isEmpty) {
          out.add(e);
        }
      } catch (_) {}
    }
    return out;
  }

  // -------------------------------------------------------------------------
  // Operations. All throw on failure so the UI can report honestly; nothing
  // here fakes success.
  // -------------------------------------------------------------------------

  String _validateName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed == '.' ||
        trimmed == '..') {
      throw const FileSystemException('Invalid file name');
    }
    return trimmed;
  }

  String parentOf(String path) {
    final p = path.replaceAll('\\', '/');
    final i = p.lastIndexOf('/');
    return i <= 0 ? '/' : p.substring(0, i);
  }

  /// A destination path in [dir] for [name] that does not collide
  /// (`name (1).ext`, `name (2).ext`, ...).
  Future<String> uniqueDestination(String dir, String name) async {
    var candidate = '$dir/$name';
    if (!await FileSystemEntity.type(candidate)
        .then((t) => t != FileSystemEntityType.notFound)) {
      return candidate;
    }
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    for (var i = 1;; i++) {
      candidate = '$dir/$stem ($i)$ext';
      final type = await FileSystemEntity.type(candidate);
      if (type == FileSystemEntityType.notFound) return candidate;
    }
  }

  Future<String> rename(FileEntry entry, String newName) async {
    final name = _validateName(newName);
    final dest = '${parentOf(entry.path)}/$name';
    if (dest == entry.path) return dest;
    if (await FileSystemEntity.type(dest) !=
        FileSystemEntityType.notFound) {
      throw FileSystemException('A file with that name already exists', dest);
    }
    if (entry.isDirectory) {
      await Directory(entry.path).rename(dest);
    } else {
      await File(entry.path).rename(dest);
    }
    return dest;
  }

  Future<String> copyTo(FileEntry entry, String destDir) async {
    final dest = await uniqueDestination(destDir, entry.name);
    if (entry.isDirectory) {
      await _copyDirectory(Directory(entry.path), Directory(dest));
    } else {
      await File(entry.path).copy(dest);
    }
    return dest;
  }

  Future<void> _copyDirectory(Directory src, Directory dest) async {
    await dest.create(recursive: true);
    await for (final entity in src.list(followLinks: false)) {
      final name = baseNameOf(entity.path);
      if (entity is Directory) {
        await _copyDirectory(entity, Directory('${dest.path}/$name'));
      } else if (entity is File) {
        await entity.copy('${dest.path}/$name');
      }
    }
  }

  /// Move = rename when possible, copy+delete across filesystems.
  Future<String> moveTo(FileEntry entry, String destDir) async {
    if (parentOf(entry.path) == destDir) return entry.path;
    final dest = await uniqueDestination(destDir, entry.name);
    try {
      if (entry.isDirectory) {
        await Directory(entry.path).rename(dest);
      } else {
        await File(entry.path).rename(dest);
      }
      return dest;
    } on FileSystemException {
      final copied = await copyTo(entry, destDir);
      await delete(entry);
      return copied;
    }
  }

  Future<void> delete(FileEntry entry) async {
    if (entry.isDirectory) {
      await Directory(entry.path).delete(recursive: true);
    } else {
      await File(entry.path).delete();
    }
  }

  /// SHA-256 of a file's contents, streamed.
  Future<String> hashFile(String path) async {
    final digest = await sha256.bind(File(path).openRead()).first;
    return digest.toString();
  }

  /// Real duplicate detection: group by size first (cheap), then confirm
  /// with SHA-256. Unreadable files are skipped, never guessed.
  Future<List<DuplicateGroup>> findDuplicates(
    List<FileEntry> files, {
    void Function(int done, int total)? onProgress,
  }) async {
    final candidates = duplicateCandidates(files);
    final total = candidates.values.fold(0, (s, g) => s + g.length);
    var done = 0;
    final groups = <DuplicateGroup>[];
    for (final sameSize in candidates.values) {
      final byHash = <String, List<FileEntry>>{};
      for (final f in sameSize) {
        try {
          final h = await hashFile(f.path);
          (byHash[h] ??= []).add(f);
        } catch (_) {
          // Unreadable: excluded from results.
        }
        onProgress?.call(++done, total);
      }
      for (final entry in byHash.entries) {
        if (entry.value.length > 1) {
          groups.add(DuplicateGroup(hash: entry.key, files: entry.value));
        }
      }
    }
    groups.sort((a, b) => b.wastedBytes.compareTo(a.wastedBytes));
    return groups;
  }
}

/// Favorite file paths, persisted in SharedPreferences.
class FavoritesStore {
  FavoritesStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'files.favorites';

  Set<String> load() => (_prefs.getStringList(_key) ?? const []).toSet();

  Future<Set<String>> toggle(String path) async {
    final set = load();
    if (!set.remove(path)) set.add(path);
    await _prefs.setStringList(_key, set.toList());
    return set;
  }

  Future<void> removeAll(Iterable<String> paths) async {
    final set = load()..removeAll(paths);
    await _prefs.setStringList(_key, set.toList());
  }
}

/// PIN hashing for the safe folder.
///
/// Honest protection level: this is an *app-level lock*, not encryption.
/// Files sit in the app-private documents directory (other apps cannot read
/// them under Android scoped storage, and they are excluded from this
/// module's own scans/listings), and the PIN gates opening that view inside
/// this app. Anyone with the unlocked device + this app's data (e.g. root or
/// a backup extraction) could still read the files. The UI says so.
class PinHasher {
  PinHasher._();

  static const iterations = 10000;

  static String generateSalt() {
    final rand = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => rand.nextInt(256)));
  }

  /// Iterated SHA-256 over salt+PIN. Returns base64.
  static String hashPin(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < iterations; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  static bool verify(String pin, String salt, String expectedHash) {
    final actual = hashPin(pin, salt);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Safe-folder state: PIN (salted hash in SharedPreferences) + files moved
/// into the app-private safe directory.
class SafeFolderService {
  SafeFolderService(this._files, this._prefs);
  final FileService _files;
  final SharedPreferences _prefs;

  static const _kSalt = 'files.safe.salt';
  static const _kHash = 'files.safe.hash';

  bool get hasPin => _prefs.getString(_kHash) != null;

  Future<void> setPin(String pin) async {
    final salt = PinHasher.generateSalt();
    await _prefs.setString(_kSalt, salt);
    await _prefs.setString(_kHash, PinHasher.hashPin(pin, salt));
  }

  bool verifyPin(String pin) {
    final salt = _prefs.getString(_kSalt);
    final hash = _prefs.getString(_kHash);
    if (salt == null || hash == null) return false;
    return PinHasher.verify(pin, salt, hash);
  }

  Future<List<FileEntry>> listFiles() async {
    final dir = await _files.safeDir();
    final out = <FileEntry>[];
    await for (final entity in dir.list(followLinks: false)) {
      final e = await _files.entryFor(entity);
      if (e != null) out.add(e);
    }
    return out;
  }

  /// Moves [entry] into the safe folder. Returns the new path.
  Future<String> moveIn(FileEntry entry) async =>
      _files.moveTo(entry, (await _files.safeDir()).path);

  /// Moves a safe-folder file back out to the downloads folder.
  Future<String> moveOut(FileEntry entry) async =>
      _files.moveTo(entry, (await _files.downloadsDir()).path);
}
