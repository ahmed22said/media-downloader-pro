import 'package:flutter_test/flutter_test.dart';
import 'package:media_downloader_pro/features/scheduler/domain/queue_logic.dart';
import 'package:media_downloader_pro/features/scheduler/domain/scheduler_entities.dart';
import 'package:media_downloader_pro/features/scheduler/domain/social_platform.dart';

ScheduledPost post({
  String id = 'p1',
  DateTime? at,
  PostStatus status = PostStatus.queued,
  Recurrence recurrence = Recurrence.none,
}) =>
    ScheduledPost(
      id: id,
      caption: 'hello',
      targetPlatforms: const [SocialPlatform.x],
      scheduledAt: at,
      status: status,
      recurrence: recurrence,
      createdAt: DateTime(2027, 1, 1),
    );

void main() {
  group('nextAutoScheduleSlot', () {
    // 2027-01-04 is a Monday.
    final monday9am = DateTime(2027, 1, 4, 9);

    test('no slots -> null', () {
      expect(
        QueueLogic.nextAutoScheduleSlot(const [], from: monday9am),
        isNull,
      );
    });

    test('same-day slot later today', () {
      final slots = [
        const AutoScheduleSlot(
            id: 'a', weekday: DateTime.monday, hour: 18, minute: 30),
      ];
      expect(
        QueueLogic.nextAutoScheduleSlot(slots, from: monday9am),
        DateTime(2027, 1, 4, 18, 30),
      );
    });

    test('slot already passed today rolls to next week', () {
      final slots = [
        const AutoScheduleSlot(
            id: 'a', weekday: DateTime.monday, hour: 8, minute: 0),
      ];
      expect(
        QueueLogic.nextAutoScheduleSlot(slots, from: monday9am),
        DateTime(2027, 1, 11, 8),
      );
    });

    test('picks earliest across weekdays', () {
      final slots = [
        const AutoScheduleSlot(
            id: 'a', weekday: DateTime.friday, hour: 9, minute: 0),
        const AutoScheduleSlot(
            id: 'b', weekday: DateTime.wednesday, hour: 9, minute: 0),
      ];
      expect(
        QueueLogic.nextAutoScheduleSlot(slots, from: monday9am),
        DateTime(2027, 1, 6, 9),
      );
    });

    test('skips occupied instants', () {
      final slots = [
        const AutoScheduleSlot(
            id: 'a', weekday: DateTime.monday, hour: 18, minute: 0),
        const AutoScheduleSlot(
            id: 'b', weekday: DateTime.tuesday, hour: 18, minute: 0),
      ];
      expect(
        QueueLogic.nextAutoScheduleSlot(
          slots,
          from: monday9am,
          occupied: [DateTime(2027, 1, 4, 18)],
        ),
        DateTime(2027, 1, 5, 18),
      );
    });

    test('exact-from instant is not reused (strictly after)', () {
      final slots = [
        const AutoScheduleSlot(
            id: 'a', weekday: DateTime.monday, hour: 9, minute: 0),
      ];
      expect(
        QueueLogic.nextAutoScheduleSlot(slots, from: monday9am),
        DateTime(2027, 1, 11, 9),
      );
    });
  });

  group('nextOccurrence', () {
    test('none -> null', () {
      expect(
        QueueLogic.nextOccurrence(DateTime(2027, 1, 4), Recurrence.none),
        isNull,
      );
    });

    test('daily and weekly keep time of day', () {
      final base = DateTime(2027, 1, 30, 18, 45);
      expect(QueueLogic.nextOccurrence(base, Recurrence.daily),
          DateTime(2027, 1, 31, 18, 45));
      expect(QueueLogic.nextOccurrence(base, Recurrence.weekly),
          DateTime(2027, 2, 6, 18, 45));
    });

    test('monthly clamps to short months', () {
      expect(
        QueueLogic.nextOccurrence(DateTime(2027, 1, 31, 10), Recurrence.monthly),
        DateTime(2027, 2, 28, 10),
      );
      expect(
        QueueLogic.nextOccurrence(DateTime(2027, 12, 15, 10), Recurrence.monthly),
        DateTime(2028, 1, 15, 10),
      );
    });
  });

  group('recurringFollowUp', () {
    test('non-recurring -> null', () {
      expect(
        QueueLogic.recurringFollowUp(post(at: DateTime(2027, 1, 4, 9)),
            now: DateTime(2027, 1, 4, 10)),
        isNull,
      );
    });

    test('queues next occurrence with a new id', () {
      final original = post(
          at: DateTime(2027, 1, 4, 9), recurrence: Recurrence.weekly);
      final next = QueueLogic.recurringFollowUp(original,
          now: DateTime(2027, 1, 4, 10))!;
      expect(next.scheduledAt, DateTime(2027, 1, 11, 9));
      expect(next.id, isNot(original.id));
      expect(next.status, PostStatus.queued);
    });

    test('published very late rolls forward past now', () {
      final original = post(
          at: DateTime(2027, 1, 4, 9), recurrence: Recurrence.daily);
      final next = QueueLogic.recurringFollowUp(original,
          now: DateTime(2027, 1, 10, 12))!;
      expect(next.scheduledAt, DateTime(2027, 1, 11, 9));
    });
  });

  group('queue ordering and due detection', () {
    final now = DateTime(2027, 1, 4, 12);
    final posts = [
      post(id: 'later', at: DateTime(2027, 1, 5, 9)),
      post(id: 'due2', at: DateTime(2027, 1, 4, 11)),
      post(id: 'due1', at: DateTime(2027, 1, 4, 9)),
      post(
          id: 'done',
          at: DateTime(2027, 1, 4, 8),
          status: PostStatus.publishedManually),
      post(id: 'draft', status: PostStatus.draft),
    ];

    test('sortQueue is soonest-first and excludes non-upcoming', () {
      expect(
        QueueLogic.sortQueue(posts).map((p) => p.id),
        ['due1', 'due2', 'later'],
      );
    });

    test('duePosts returns only arrived queued posts, in order', () {
      expect(
        QueueLogic.duePosts(posts, now: now).map((p) => p.id),
        ['due1', 'due2'],
      );
    });

    test('postsOnDay matches local calendar day', () {
      expect(
        QueueLogic.postsOnDay(posts, DateTime(2027, 1, 4)).map((p) => p.id),
        ['done', 'due1', 'due2'],
      );
      expect(QueueLogic.postsOnDay(posts, DateTime(2027, 1, 6)), isEmpty);
    });
  });
}
