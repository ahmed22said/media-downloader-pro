import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:media_downloader_pro/features/scheduler/data/scheduler_repository.dart';
import 'package:media_downloader_pro/features/scheduler/domain/scheduler_entities.dart';
import 'package:media_downloader_pro/features/scheduler/domain/social_platform.dart';

void main() {
  late Directory tempDir;
  late SchedulerRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('scheduler_test_');
    repo = SchedulerRepository(directory: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('missing file loads as empty data', () async {
    final data = await repo.load();
    expect(data.posts, isEmpty);
    expect(data.drafts, isEmpty);
    expect(data.slots, isEmpty);
  });

  test('JSON roundtrip preserves everything', () async {
    final original = SchedulerData(
      posts: [
        ScheduledPost(
          id: 'p1',
          caption: 'مرحبا بالعالم #test',
          mediaPaths: const ['/tmp/a.mp4', '/tmp/b.jpg'],
          targetPlatforms: const [SocialPlatform.x, SocialPlatform.tiktok],
          captionOverrides: const {SocialPlatform.x: 'short'},
          scheduledAt: DateTime(2027, 1, 20, 18, 30),
          status: PostStatus.queued,
          recurrence: Recurrence.weekly,
          createdAt: DateTime(2027, 1, 1, 9),
        ),
      ],
      drafts: [
        Draft(
          id: 'd1',
          caption: 'draft caption',
          targetPlatforms: const [SocialPlatform.instagram],
          createdAt: DateTime(2027, 1, 2),
          updatedAt: DateTime(2027, 1, 3),
        ),
      ],
      slots: const [
        AutoScheduleSlot(id: 's1', weekday: DateTime.monday, hour: 9, minute: 15),
      ],
      accounts: const [
        SocialAccount(
          platform: SocialPlatform.facebook,
          displayName: 'My Page',
          connectionStatus: ConnectionStatus.notConnected,
        ),
      ],
      templates: const [
        CaptionTemplate(id: 't1', name: 'Promo', body: 'Check this out!'),
      ],
      hashtagSets: const [
        HashtagSet(id: 'h1', name: 'Travel', hashtags: ['travel', '#egypt']),
      ],
    );

    await repo.save(original);
    final loaded = await repo.load();

    expect(loaded.posts, hasLength(1));
    final post = loaded.posts.single;
    expect(post.id, 'p1');
    expect(post.caption, 'مرحبا بالعالم #test');
    expect(post.mediaPaths, ['/tmp/a.mp4', '/tmp/b.jpg']);
    expect(post.targetPlatforms,
        [SocialPlatform.x, SocialPlatform.tiktok]);
    expect(post.captionOverrides, {SocialPlatform.x: 'short'});
    expect(post.scheduledAt, DateTime(2027, 1, 20, 18, 30));
    expect(post.status, PostStatus.queued);
    expect(post.recurrence, Recurrence.weekly);

    expect(loaded.drafts.single.caption, 'draft caption');
    expect(loaded.slots.single.weekday, DateTime.monday);
    expect(loaded.slots.single.minute, 15);
    expect(loaded.accounts.single.displayName, 'My Page');
    expect(loaded.templates.single.body, 'Check this out!');
    expect(loaded.hashtagSets.single.insertText, '#travel #egypt');
  });

  test('corrupt file loads as empty data instead of throwing', () async {
    await File('${tempDir.path}/scheduler_data.json')
        .writeAsString('not json {{{');
    final data = await repo.load();
    expect(data.posts, isEmpty);
  });

  test('mergeAccounts never invents a connection', () {
    final merged = mergeAccounts(const [], (_) => false);
    expect(merged, hasLength(SocialPlatform.values.length));
    expect(
      merged.every(
          (a) => a.connectionStatus == ConnectionStatus.notConnected),
      isTrue,
    );

    final configured = mergeAccounts(
      const [],
      (p) => p == SocialPlatform.facebook,
    );
    expect(
      configured
          .firstWhere((a) => a.platform == SocialPlatform.facebook)
          .connectionStatus,
      ConnectionStatus.oauthConfigured,
    );
  });

  test('draft converts to a queued scheduled post', () {
    final draft = Draft(
      id: 'd1',
      caption: 'hi',
      mediaPaths: const ['/tmp/a.mp4'],
      targetPlatforms: const [SocialPlatform.threads],
      recurrence: Recurrence.daily,
      createdAt: DateTime(2027, 1, 1),
      updatedAt: DateTime(2027, 1, 1),
    );
    final post = draft.toScheduledPost(DateTime(2027, 1, 5, 10));
    expect(post.status, PostStatus.queued);
    expect(post.scheduledAt, DateTime(2027, 1, 5, 10));
    expect(post.caption, 'hi');
    expect(post.recurrence, Recurrence.daily);
    expect(post.id, isNot('d1'));
  });
}
