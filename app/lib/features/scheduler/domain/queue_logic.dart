import 'scheduler_entities.dart';
import 'social_platform.dart';

/// Pure queue/scheduling logic — no I/O, fully unit-tested.
class QueueLogic {
  QueueLogic._();

  /// Next occurrence of any [slot] strictly after [from], skipping
  /// instants already taken by [occupied] (queued post times).
  /// Searches up to [horizonDays] ahead; null when no slot exists or
  /// every occurrence in the horizon is occupied.
  static DateTime? nextAutoScheduleSlot(
    List<AutoScheduleSlot> slots, {
    required DateTime from,
    Iterable<DateTime> occupied = const [],
    int horizonDays = 56,
  }) {
    if (slots.isEmpty) return null;
    final taken = occupied.map((d) => d.millisecondsSinceEpoch).toSet();
    DateTime? best;
    for (var dayOffset = 0; dayOffset <= horizonDays; dayOffset++) {
      final day = DateTime(from.year, from.month, from.day + dayOffset);
      for (final slot in slots) {
        if (slot.weekday != day.weekday) continue;
        final candidate =
            DateTime(day.year, day.month, day.day, slot.hour, slot.minute);
        if (!candidate.isAfter(from)) continue;
        if (taken.contains(candidate.millisecondsSinceEpoch)) continue;
        if (best == null || candidate.isBefore(best)) best = candidate;
      }
      // Days are scanned in order; once a candidate is found on this
      // day, no later day can beat it.
      if (best != null) return best;
    }
    return best;
  }

  /// Next occurrence for a recurring post scheduled at [current].
  /// Monthly clamps the day to the target month's length
  /// (Jan 31 -> Feb 28/29, then Mar 28/29 — it does not drift back).
  /// Returns null for [Recurrence.none].
  static DateTime? nextOccurrence(DateTime current, Recurrence recurrence) {
    switch (recurrence) {
      case Recurrence.none:
        return null;
      case Recurrence.daily:
        return DateTime(current.year, current.month, current.day + 1,
            current.hour, current.minute, current.second);
      case Recurrence.weekly:
        return DateTime(current.year, current.month, current.day + 7,
            current.hour, current.minute, current.second);
      case Recurrence.monthly:
        final year = current.month == 12 ? current.year + 1 : current.year;
        final month = current.month == 12 ? 1 : current.month + 1;
        final lastDay = DateTime(year, month + 1, 0).day;
        final day = current.day > lastDay ? lastDay : current.day;
        return DateTime(
            year, month, day, current.hour, current.minute, current.second);
    }
  }

  /// The follow-up post to queue after [post] is marked published,
  /// or null when it does not recur. If the computed occurrence is
  /// already in the past (published late), it rolls forward until it
  /// is after [now] so the queue never gains an instantly-due post.
  static ScheduledPost? recurringFollowUp(
    ScheduledPost post, {
    required DateTime now,
  }) {
    final base = post.scheduledAt;
    if (base == null || post.recurrence == Recurrence.none) return null;
    var next = nextOccurrence(base, post.recurrence);
    var guard = 0;
    while (next != null && !next.isAfter(now) && guard++ < 1000) {
      next = nextOccurrence(next, post.recurrence);
    }
    if (next == null) return null;
    return post.copyWith(
      id: newSchedulerId(),
      scheduledAt: next,
      status: PostStatus.queued,
      createdAt: now,
      clearPublishedAt: true,
    );
  }

  /// Upcoming posts (queued/reminded with a time), soonest first.
  static List<ScheduledPost> sortQueue(Iterable<ScheduledPost> posts) {
    final upcoming = posts.where((p) => p.isUpcoming).toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    return upcoming;
  }

  /// Posts whose time has arrived and still await manual publishing.
  static List<ScheduledPost> duePosts(
    Iterable<ScheduledPost> posts, {
    required DateTime now,
  }) =>
      sortQueue(posts).where((p) => !p.scheduledAt!.isAfter(now)).toList();

  /// Posts scheduled on the local calendar day of [day] (any status
  /// except drafts without a time), soonest first.
  static List<ScheduledPost> postsOnDay(
    Iterable<ScheduledPost> posts,
    DateTime day,
  ) {
    final result = posts.where((p) {
      final at = p.scheduledAt;
      return at != null &&
          at.year == day.year &&
          at.month == day.month &&
          at.day == day.day;
    }).toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    return result;
  }
}

/// Caption length validation against real platform limits.
class CaptionValidator {
  CaptionValidator._();

  /// Character count as users see it (Unicode code points; emoji
  /// sequences may count as more than one — platforms differ too).
  static int charCount(String text) => text.runes.length;

  static bool fits(String text, SocialPlatform platform) =>
      charCount(text) <= platform.captionLimit;

  /// Remaining characters (negative when over the limit).
  static int remaining(String text, SocialPlatform platform) =>
      platform.captionLimit - charCount(text);

  /// Platforms (from [targets]) whose effective caption — the override
  /// when present, else [caption] — exceeds the platform limit,
  /// mapped to how many characters over they are.
  static Map<SocialPlatform, int> overLimit({
    required String caption,
    required Iterable<SocialPlatform> targets,
    Map<SocialPlatform, String> overrides = const {},
  }) {
    final out = <SocialPlatform, int>{};
    for (final platform in targets) {
      final effective = overrides[platform] ?? caption;
      final over = charCount(effective) - platform.captionLimit;
      if (over > 0) out[platform] = over;
    }
    return out;
  }
}
