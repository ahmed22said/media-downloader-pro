import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import '../../lib/domain/entities/download_task.dart';

void main() {
  group('DownloadTask JSON', () {
    test('round-trips all fields', () {
      final task = DownloadTask(
        id: 'task-1',
        title: 'My Video',
        sourceUrl: 'https://example.com/my-video.mp4',
        status: DownloadStatus.paused,
        progress: 0.42,
        downloadedBytes: 4200,
        totalBytes: 10000,
        speedBytesPerSec: 1234.5,
        eta: const Duration(seconds: 5),
        filePath: '/docs/downloads/My Video.mp4',
        errorMessage: 'Interrupted',
        createdAt: DateTime.utc(2026, 12, 31, 10, 30),
        isFavorite: true,
        downloadUrl: 'https://cdn.example.com/my-video.mp4',
        formatLabel: 'MP4 • 9.8 KB',
        container: 'mp4',
      );

      final decoded = DownloadTask.fromJson(
        jsonDecode(jsonEncode(task.toJson())) as Map<String, dynamic>,
      );

      expect(decoded, task);
      expect(decoded.status, DownloadStatus.paused);
      expect(decoded.eta, const Duration(seconds: 5));
      expect(decoded.isFavorite, isTrue);
    });

    test('round-trips nulls', () {
      final task = DownloadTask(
        id: 'task-2',
        title: 'Queued',
        sourceUrl: 'https://example.com/a.mp3',
        status: DownloadStatus.queued,
        createdAt: DateTime.utc(2027, 1, 1),
      );
      final decoded = DownloadTask.fromJson(
        jsonDecode(jsonEncode(task.toJson())) as Map<String, dynamic>,
      );
      expect(decoded, task);
      expect(decoded.totalBytes, isNull);
      expect(decoded.eta, isNull);
      expect(decoded.filePath, isNull);
      expect(decoded.errorMessage, isNull);
    });

    test('unknown status in stored JSON becomes failed, not a crash', () {
      final decoded = DownloadTask.fromJson({
        'id': 'x',
        'title': 't',
        'sourceUrl': 'https://example.com/a.mp4',
        'status': 'some_future_status',
        'createdAt': '2027-01-01T00:00:00.000Z',
      });
      expect(decoded.status, DownloadStatus.failed);
    });
  });

  group('copyWith', () {
    test('can clear nullable fields', () {
      final task = DownloadTask(
        id: 'task-3',
        title: 'T',
        sourceUrl: 'https://example.com/a.mp4',
        status: DownloadStatus.downloading,
        eta: const Duration(seconds: 3),
        errorMessage: 'oops',
        totalBytes: 100,
        createdAt: DateTime.utc(2027),
      );
      final cleared = task.copyWith(eta: null, errorMessage: null);
      expect(cleared.eta, isNull);
      expect(cleared.errorMessage, isNull);
      expect(cleared.totalBytes, 100); // untouched fields preserved

      final updated = task.copyWith(status: DownloadStatus.completed);
      expect(updated.eta, const Duration(seconds: 3));
      expect(updated.errorMessage, 'oops');
    });
  });
}
