import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/features/files/data/file_service.dart';
import 'package:media_downloader_pro/features/files/domain/file_entry.dart';

FileEntry entry(String path, int size, {DateTime? modified, bool dir = false}) {
  return FileEntry(
    path: path,
    name: baseNameOf(path),
    isDirectory: dir,
    size: size,
    modified: modified ?? DateTime(2026, 1, 1),
  );
}

void main() {
  group('category classification', () {
    test('by extension, case-insensitive', () {
      expect(categoryForPath('/a/movie.MP4'), FileCategory.videos);
      expect(categoryForPath('/a/song.flac'), FileCategory.music);
      expect(categoryForPath('/a/photo.HEIC'), FileCategory.images);
      expect(categoryForPath('/a/report.pdf'), FileCategory.documents);
      expect(categoryForPath('/a/archive.zip'), FileCategory.other);
      expect(categoryForPath('/a/noext'), FileCategory.other);
      expect(categoryForPath('/a/.hidden'), FileCategory.other);
    });

    test('mime types', () {
      expect(mimeForPath('x.mp4'), 'video/mp4');
      expect(mimeForPath('x.unknownext'), 'application/octet-stream');
    });

    test('downloads filter is location-based and recursive', () {
      final files = [
        entry('/docs/downloads/a.mp4', 10),
        entry('/docs/downloads/sub/b.mp3', 10),
        entry('/docs/other/c.mp4', 10),
        entry('/docs/downloads2/d.mp4', 10),
      ];
      final dl = filterByCategory(files, FileCategory.downloads,
          downloadsDir: '/docs/downloads');
      expect(dl.map((e) => e.name), ['a.mp4', 'b.mp3']);
    });
  });

  group('sort and search', () {
    final files = [
      entry('/x/Bravo.mp4', 300, modified: DateTime(2026, 1, 3)),
      entry('/x/alpha.mp4', 100, modified: DateTime(2026, 1, 1)),
      entry('/x/Charlie.mp4', 200, modified: DateTime(2026, 1, 2)),
      entry('/x/folder', 0, dir: true),
    ];

    test('name ascending, directories first', () {
      final sorted = sortEntries(files, FileSortField.name);
      expect(sorted.map((e) => e.name),
          ['folder', 'alpha.mp4', 'Bravo.mp4', 'Charlie.mp4']);
    });

    test('size descending', () {
      final sorted =
          sortEntries(files, FileSortField.size, ascending: false);
      expect(sorted.where((e) => !e.isDirectory).map((e) => e.size),
          [300, 200, 100]);
    });

    test('date ascending', () {
      final sorted = sortEntries(
          files.where((e) => !e.isDirectory).toList(), FileSortField.date);
      expect(sorted.map((e) => e.name),
          ['alpha.mp4', 'Charlie.mp4', 'Bravo.mp4']);
    });

    test('search is case-insensitive substring', () {
      expect(searchEntries(files, 'ALP').map((e) => e.name), ['alpha.mp4']);
      expect(searchEntries(files, '  '), files);
      expect(searchEntries(files, 'zzz'), isEmpty);
    });
  });

  group('storage aggregation and cleanup', () {
    final files = [
      entry('/docs/downloads/big.mp4', 200 * 1024 * 1024,
          modified: DateTime(2025, 1, 1)),
      entry('/docs/downloads/song.mp3', 5 * 1024 * 1024,
          modified: DateTime(2026, 6, 1)),
      entry('/docs/pic.jpg', 2 * 1024 * 1024),
      entry('/docs/downloads/movie.mp4.part', 50 * 1024 * 1024),
      entry('/docs/notes.txt', 1024),
    ];

    test('aggregate by category', () {
      final stats = aggregateByCategory(files);
      expect(stats[FileCategory.videos]!.count, 1);
      expect(stats[FileCategory.videos]!.bytes, 200 * 1024 * 1024);
      expect(stats[FileCategory.music]!.count, 1);
      expect(stats[FileCategory.images]!.count, 1);
      expect(stats[FileCategory.documents]!.count, 1);
      expect(stats[FileCategory.other]!.count, 1); // .part
    });

    test('largest files limited and ordered', () {
      final largest = largestFiles(files, limit: 2);
      expect(largest.map((e) => e.name), ['big.mp4', 'movie.mp4.part']);
    });

    test('cleanup suggestions find large, old, temp', () {
      final suggestions = cleanupSuggestions(
        files,
        downloadsDir: '/docs/downloads',
        now: DateTime(2026, 7, 1),
      );
      final byKind = {for (final s in suggestions) s.kind: s};
      expect(byKind[CleanupKind.largeFiles]!.entries.map((e) => e.name),
          ['big.mp4']);
      expect(byKind[CleanupKind.oldDownloads]!.entries.map((e) => e.name),
          contains('big.mp4'));
      expect(byKind[CleanupKind.tempFiles]!.entries.map((e) => e.name),
          ['movie.mp4.part']);
      expect(byKind[CleanupKind.tempFiles]!.totalBytes, 50 * 1024 * 1024);
    });
  });

  group('duplicate detection (real temp files)', () {
    late Directory tmp;
    late FileService service;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('fm_test');
      service = FileService(documentsOverride: tmp);
    });
    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    Future<FileEntry> write(String name, List<int> bytes) async {
      final f = File('${tmp.path}/$name');
      await f.writeAsBytes(bytes);
      return (await service.entryFor(f))!;
    }

    test('groups identical content, ignores same-size different content',
        () async {
      final a = await write('a.bin', [1, 2, 3, 4, 5]);
      final b = await write('b.bin', [1, 2, 3, 4, 5]);
      final c = await write('c.bin', [9, 9, 9, 9, 9]); // same size, diff hash
      final d = await write('d.bin', [1, 2, 3]); // unique size
      final groups = await service.findDuplicates([a, b, c, d]);
      expect(groups, hasLength(1));
      expect(groups.single.files.map((e) => e.name).toSet(), {'a.bin', 'b.bin'});
      expect(groups.single.wastedBytes, 5);
    });

    test('empty files are not duplicates', () async {
      final a = await write('e1.bin', []);
      final b = await write('e2.bin', []);
      expect(await service.findDuplicates([a, b]), isEmpty);
    });

    test('copy/move/rename/delete are real', () async {
      final a = await write('orig.txt', [104, 105]);
      final copiedPath = await service.copyTo(a, tmp.path);
      expect(baseNameOf(copiedPath), 'orig (1).txt');
      expect(await File(copiedPath).readAsBytes(), [104, 105]);

      final renamed = await service.rename(a, 'renamed.txt');
      expect(await File(renamed).exists(), isTrue);
      expect(await File(a.path).exists(), isFalse);

      final sub = await Directory('${tmp.path}/sub').create();
      final moved = await service.moveTo(
          (await service.entryFor(File(renamed)))!, sub.path);
      expect(moved, '${sub.path}/renamed.txt');

      await service.delete((await service.entryFor(File(moved)))!);
      expect(await File(moved).exists(), isFalse);
    });

    test('scan excludes the safe folder', () async {
      await write('visible.txt', [1]);
      final safe = await service.safeDir();
      await File('${safe.path}/secret.txt').writeAsBytes([2]);
      final scanned = await service.scanAll();
      expect(scanned.map((e) => e.name), contains('visible.txt'));
      expect(scanned.map((e) => e.name), isNot(contains('secret.txt')));
    });
  });

  group('PIN hashing and safe folder', () {
    test('hash verifies only the right PIN; salt changes hash', () {
      final salt1 = PinHasher.generateSalt();
      final salt2 = PinHasher.generateSalt();
      final hash = PinHasher.hashPin('1234', salt1);
      expect(PinHasher.verify('1234', salt1, hash), isTrue);
      expect(PinHasher.verify('0000', salt1, hash), isFalse);
      expect(PinHasher.hashPin('1234', salt2), isNot(hash));
      expect(hash, isNot(contains('1234')));
    });

    test('safe folder round-trip with mocked prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final tmp = await Directory.systemTemp.createTemp('fm_safe');
      addTearDown(() => tmp.delete(recursive: true));
      final service = FileService(documentsOverride: tmp);
      final safe = SafeFolderService(service, prefs);

      expect(safe.hasPin, isFalse);
      await safe.setPin('2468');
      expect(safe.hasPin, isTrue);
      expect(safe.verifyPin('2468'), isTrue);
      expect(safe.verifyPin('1111'), isFalse);

      final f = File('${tmp.path}/doc.pdf');
      await f.writeAsBytes([1, 2, 3]);
      final inPath = await safe.moveIn((await service.entryFor(f))!);
      expect(await File(inPath).exists(), isTrue);
      expect(await f.exists(), isFalse);
      expect((await safe.listFiles()).map((e) => e.name), ['doc.pdf']);

      final outPath =
          await safe.moveOut((await safe.listFiles()).single);
      expect(outPath, contains('/downloads/'));
      expect(await File(outPath).exists(), isTrue);
      expect(await safe.listFiles(), isEmpty);
    });

    test('favorites persist and toggle', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = FavoritesStore(prefs);
      expect(store.load(), isEmpty);
      await store.toggle('/a/b.mp4');
      expect(store.load(), {'/a/b.mp4'});
      await store.toggle('/a/b.mp4');
      expect(store.load(), isEmpty);
    });
  });
}
