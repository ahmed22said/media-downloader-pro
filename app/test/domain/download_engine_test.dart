import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/data/download/connectivity_checker.dart';
import '../../lib/data/download/download_engine.dart';
import '../../lib/data/download/download_notifications.dart';
import '../../lib/data/download/download_settings.dart';
import '../../lib/data/download/download_task_store.dart';
import '../../lib/domain/entities/download_task.dart';
import '../../lib/domain/entities/media_info.dart';
import '../../lib/domain/entities/platform_type.dart';
import 'helpers/mock_http_adapter.dart';

class FakeConnectivity implements ConnectivityChecker {
  FakeConnectivity(this.status);
  ConnectivityStatus status;
  @override
  Future<ConnectivityStatus> check() async => status;
}

MediaInfo infoFor(String name, {int? sizeBytes}) {
  final url = 'https://example.com/$name.mp4';
  return MediaInfo(
    id: 'id-$name',
    title: name,
    sourceUrl: url,
    platform: PlatformType.directUrl,
    formats: [
      MediaFormat(
        id: 'f-$name',
        label: 'MP4',
        container: 'mp4',
        sizeBytes: sizeBytes,
        downloadUrl: url,
      ),
    ],
  );
}

void main() {
  late Directory tempDir;
  late InMemoryDownloadTaskStore store;
  final engines = <DownloadEngine>[];

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('download_engine_test');
    store = InMemoryDownloadTaskStore();
  });

  tearDown(() async {
    for (final engine in engines) {
      await engine.dispose();
    }
    engines.clear();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  DownloadEngine makeEngine(
    MockHttpAdapter adapter, {
    DownloadSettings settings = const DownloadSettings(),
    ConnectivityStatus connectivity = ConnectivityStatus.wifi,
  }) {
    final engine = DownloadEngine(
      dio: dioWithAdapter(adapter),
      downloadDirectoryProvider: () async => tempDir,
      store: store,
      notifier: const NoopDownloadNotifier(),
      connectivity: FakeConnectivity(connectivity),
      settings: settings,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    engines.add(engine);
    return engine;
  }

  Future<DownloadTask> waitFor(
    DownloadEngine engine,
    String id,
    bool Function(DownloadTask) predicate,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (DateTime.now().isBefore(deadline)) {
      for (final task in engine.tasks) {
        if (task.id == id && predicate(task)) return task;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('Timed out waiting for task $id; tasks: ${engine.tasks}');
  }

  test('downloads a file to completion with real bytes', () async {
    final payload = List<int>.filled(1000, 7);
    final adapter = MockHttpAdapter((_) => bytesResponse(payload, headers: {
          Headers.contentTypeHeader: ['video/mp4'],
        }));
    final engine = makeEngine(adapter);
    await engine.init();

    final info = infoFor('movie', sizeBytes: 1000);
    final queued = await engine.enqueue(info, info.formats.single);
    final done = await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.completed);

    expect(done.progress, 1);
    expect(done.downloadedBytes, 1000);
    expect(done.totalBytes, 1000);
    final file = File(done.filePath!);
    expect(await file.exists(), isTrue);
    expect(await file.length(), 1000);
    expect(await File('${done.filePath}.part').exists(), isFalse);
    // Persisted for history/restore.
    expect(store.tasks.single.status, DownloadStatus.completed);
  });

  test('pause keeps partial file; resume sends Range and completes',
      () async {
    var requestCount = 0;
    final adapter = MockHttpAdapter((options) {
      requestCount++;
      if (requestCount == 1) {
        final controller = StreamController<Uint8List>();
        controller.add(Uint8List.fromList(List<int>.filled(400, 1)));
        // Stream then hangs until pause cancels it.
        return ResponseBody(controller.stream, 200, headers: {
          Headers.contentTypeHeader: ['video/mp4'],
          Headers.contentLengthHeader: ['1000'],
        });
      }
      expect(
          options.headers.entries
              .firstWhere((e) => e.key.toLowerCase() == 'range')
              .value,
          'bytes=400-');
      return bytesResponse(List<int>.filled(600, 2), statusCode: 206, headers: {
        Headers.contentTypeHeader: ['video/mp4'],
        'content-range': ['bytes 400-999/1000'],
      });
    });
    final engine = makeEngine(adapter);
    await engine.init();

    final info = infoFor('resumable', sizeBytes: 1000);
    final queued = await engine.enqueue(info, info.formats.single);
    await waitFor(engine, queued.id,
        (t) => t.status == DownloadStatus.downloading && t.downloadedBytes >= 400);

    await engine.pause(queued.id);
    final paused = await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.paused);
    expect(paused.downloadedBytes, 400);
    expect(await File('${paused.filePath}.part').length(), 400);

    await engine.resume(queued.id);
    final done = await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.completed);
    expect(await File(done.filePath!).length(), 1000);
  });

  test('server ignoring Range restarts instead of corrupting the file',
      () async {
    var requestCount = 0;
    final adapter = MockHttpAdapter((options) {
      requestCount++;
      if (requestCount == 1) {
        final controller = StreamController<Uint8List>();
        controller.add(Uint8List.fromList(List<int>.filled(400, 1)));
        return ResponseBody(controller.stream, 200, headers: {
          Headers.contentTypeHeader: ['video/mp4'],
          Headers.contentLengthHeader: ['1000'],
        });
      }
      // Ignores Range: full body with 200.
      return bytesResponse(List<int>.filled(1000, 3), headers: {
        Headers.contentTypeHeader: ['video/mp4'],
      });
    });
    final engine = makeEngine(adapter);
    await engine.init();

    final info = infoFor('norange', sizeBytes: 1000);
    final queued = await engine.enqueue(info, info.formats.single);
    await waitFor(engine, queued.id, (t) => t.downloadedBytes >= 400);
    await engine.pause(queued.id);
    await waitFor(engine, queued.id, (t) => t.status == DownloadStatus.paused);

    await engine.resume(queued.id);
    final done = await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.completed);
    expect(await File(done.filePath!).length(), 1000); // not 1400
  });

  test('queue respects maxConcurrent and cancel frees the slot', () async {
    final adapter = MockHttpAdapter((options) {
      if (options.uri.path.contains('first')) {
        final controller = StreamController<Uint8List>();
        controller.add(Uint8List.fromList(List<int>.filled(10, 1)));
        return ResponseBody(controller.stream, 200, headers: {
          Headers.contentTypeHeader: ['video/mp4'],
          Headers.contentLengthHeader: ['1000'],
        });
      }
      return bytesResponse(List<int>.filled(50, 2), headers: {
        Headers.contentTypeHeader: ['video/mp4'],
      });
    });
    final engine = makeEngine(
      adapter,
      settings: const DownloadSettings(maxConcurrent: 1),
    );
    await engine.init();

    final first = infoFor('first', sizeBytes: 1000);
    final second = infoFor('second', sizeBytes: 50);
    final firstTask = await engine.enqueue(first, first.formats.single);
    final secondTask = await engine.enqueue(second, second.formats.single);

    await waitFor(engine, firstTask.id,
        (t) => t.status == DownloadStatus.downloading);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final secondNow =
        engine.tasks.firstWhere((t) => t.id == secondTask.id);
    expect(secondNow.status, DownloadStatus.queued);

    await engine.cancel(firstTask.id);
    await waitFor(
        engine, firstTask.id, (t) => t.status == DownloadStatus.canceled);
    final secondDone = await waitFor(
        engine, secondTask.id, (t) => t.status == DownloadStatus.completed);
    expect(await File(secondDone.filePath!).length(), 50);
  });

  test('transient 500 is retried with backoff and then succeeds', () async {
    var requestCount = 0;
    final adapter = MockHttpAdapter((_) {
      requestCount++;
      if (requestCount == 1) return emptyResponse(statusCode: 500);
      return bytesResponse(List<int>.filled(64, 9), headers: {
        Headers.contentTypeHeader: ['video/mp4'],
      });
    });
    final engine = makeEngine(adapter);
    await engine.init();

    final info = infoFor('flaky', sizeBytes: 64);
    final queued = await engine.enqueue(info, info.formats.single);
    final done = await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.completed);
    expect(requestCount, 2);
    expect(await File(done.filePath!).length(), 64);
  });

  test('404 fails without endless retries', () async {
    var requestCount = 0;
    final adapter = MockHttpAdapter((_) {
      requestCount++;
      return emptyResponse(statusCode: 404);
    });
    final engine = makeEngine(adapter);
    await engine.init();

    final info = infoFor('gone');
    final queued = await engine.enqueue(info, info.formats.single);
    final failed = await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.failed);
    expect(failed.errorMessage, contains('404'));
    expect(requestCount, 1);
  });

  test('Wi-Fi-only blocks start until setting/connection allows it',
      () async {
    final adapter = MockHttpAdapter((_) =>
        bytesResponse(List<int>.filled(10, 1), headers: {
          Headers.contentTypeHeader: ['video/mp4'],
        }));
    final engine = makeEngine(
      adapter,
      settings: const DownloadSettings(wifiOnly: true),
      connectivity: ConnectivityStatus.other,
    );
    await engine.init();

    final info = infoFor('wifionly', sizeBytes: 10);
    final queued = await engine.enqueue(info, info.formats.single);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final blocked = engine.tasks.firstWhere((t) => t.id == queued.id);
    expect(blocked.status, DownloadStatus.queued);
    expect(blocked.errorMessage, contains('Wi-Fi'));
    expect(adapter.requests, isEmpty);

    await engine.updateSettings(const DownloadSettings(wifiOnly: false));
    await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.completed);
  });

  test('size limit guard rejects oversized known file at enqueue', () async {
    final adapter = MockHttpAdapter((_) => emptyResponse());
    final engine = makeEngine(
      adapter,
      settings: const DownloadSettings(maxFileSizeBytes: 100),
    );
    await engine.init();

    final info = infoFor('huge', sizeBytes: 100000);
    final task = await engine.enqueue(info, info.formats.single);
    expect(task.status, DownloadStatus.failed);
    expect(task.errorMessage, contains('size limit'));
    expect(adapter.requests, isEmpty);
  });

  test('interrupted download is restored as paused, not downloading',
      () async {
    final filePath = '${tempDir.path}/interrupted.mp4';
    await File('$filePath.part').writeAsBytes(List<int>.filled(25, 1));
    store.tasks = [
      DownloadTask(
        id: 'old-1',
        title: 'interrupted',
        sourceUrl: 'https://example.com/interrupted.mp4',
        status: DownloadStatus.downloading,
        progress: 0.5,
        downloadedBytes: 50,
        totalBytes: 100,
        filePath: filePath,
        createdAt: DateTime.utc(2026, 12, 31),
        downloadUrl: 'https://example.com/interrupted.mp4',
        container: 'mp4',
      ),
    ];
    final adapter = MockHttpAdapter((_) => emptyResponse());
    final engine = makeEngine(adapter);
    await engine.init();

    final restored = engine.tasks.single;
    expect(restored.status, DownloadStatus.paused);
    expect(restored.errorMessage, contains('Interrupted'));
    // Byte count reconciled with the actual .part file (25, not stale 50).
    expect(restored.downloadedBytes, 25);
  });

  test('favourite toggle persists', () async {
    final adapter = MockHttpAdapter((_) =>
        bytesResponse(List<int>.filled(10, 1), headers: {
          Headers.contentTypeHeader: ['video/mp4'],
        }));
    final engine = makeEngine(adapter);
    await engine.init();
    final info = infoFor('fav', sizeBytes: 10);
    final queued = await engine.enqueue(info, info.formats.single);
    await waitFor(
        engine, queued.id, (t) => t.status == DownloadStatus.completed);

    await engine.toggleFavorite(queued.id);
    expect(engine.tasks.single.isFavorite, isTrue);
    expect(store.tasks.single.isFavorite, isTrue);
  });
}
