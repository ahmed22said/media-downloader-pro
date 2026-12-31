import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/oauth_config.dart';
import '../data/scheduler_notifications.dart';
import '../data/scheduler_repository.dart';
import '../domain/queue_logic.dart';
import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';

/// Overridable in tests.
final schedulerRepositoryProvider =
    Provider<SchedulerRepository>((ref) => SchedulerRepository());

final schedulerNotifierProvider =
    Provider<SchedulerNotifier>((ref) => LocalSchedulerNotifier());

/// Null while loading from disk.
final schedulerDataProvider =
    StateNotifierProvider<SchedulerController, SchedulerData?>(
  (ref) => SchedulerController(
    ref.watch(schedulerRepositoryProvider),
    ref.watch(schedulerNotifierProvider),
  ),
);

class SchedulerController extends StateNotifier<SchedulerData?> {
  SchedulerController(this._repo, this._notifier) : super(null) {
    unawaited(_load());
  }

  final SchedulerRepository _repo;
  final SchedulerNotifier _notifier;

  Future<void> _load() async {
    final data = await _repo.load();
    state = data.copyWith(
      accounts: mergeAccounts(data.accounts, OAuthConfig.isConfigured),
    );
  }

  Future<void> _update(SchedulerData next) async {
    state = next;
    await _repo.save(next);
  }

  SchedulerData get _data => state ?? const SchedulerData();

  // --- Posts ---------------------------------------------------------

  Future<void> upsertPost(ScheduledPost post,
      {required String reminderTitle}) async {
    final posts = [..._data.posts];
    final i = posts.indexWhere((p) => p.id == post.id);
    if (i >= 0) {
      posts[i] = post;
    } else {
      posts.add(post);
    }
    await _update(_data.copyWith(posts: posts));
    await _notifier.cancelReminder(post);
    if (post.isUpcoming) {
      await _notifier.scheduleReminder(post,
          title: reminderTitle, body: _reminderBody(post));
    }
  }

  Future<void> deletePost(ScheduledPost post) async {
    await _notifier.cancelReminder(post);
    await _update(_data.copyWith(
      posts: _data.posts.where((p) => p.id != post.id).toList(),
    ));
  }

  /// Marks [post] published by hand and, when it recurs, queues the
  /// next occurrence automatically.
  Future<void> markPublished(ScheduledPost post,
      {required String reminderTitle}) async {
    final now = DateTime.now();
    await _notifier.cancelReminder(post);
    final published = post.copyWith(
      status: PostStatus.publishedManually,
      publishedAt: now,
    );
    final posts = _data.posts
        .map((p) => p.id == post.id ? published : p)
        .toList();
    final followUp = QueueLogic.recurringFollowUp(post, now: now);
    if (followUp != null) posts.add(followUp);
    await _update(_data.copyWith(posts: posts));
    if (followUp != null) {
      await _notifier.scheduleReminder(followUp,
          title: reminderTitle, body: _reminderBody(followUp));
    }
  }

  String _reminderBody(ScheduledPost post) {
    final names = post.targetPlatforms.map((p) => p.displayName).join(', ');
    final caption = post.caption.trim();
    final snippet =
        caption.length > 80 ? '${caption.substring(0, 80)}…' : caption;
    return [if (names.isNotEmpty) names, if (snippet.isNotEmpty) snippet]
        .join(' • ');
  }

  // --- Drafts --------------------------------------------------------

  Future<void> upsertDraft(Draft draft) async {
    final drafts = [..._data.drafts];
    final i = drafts.indexWhere((d) => d.id == draft.id);
    if (i >= 0) {
      drafts[i] = draft;
    } else {
      drafts.add(draft);
    }
    await _update(_data.copyWith(drafts: drafts));
  }

  Future<void> deleteDraft(Draft draft) async {
    await _update(_data.copyWith(
      drafts: _data.drafts.where((d) => d.id != draft.id).toList(),
    ));
  }

  // --- Slots ---------------------------------------------------------

  Future<void> addSlot(AutoScheduleSlot slot) async {
    if (_data.slots.contains(slot)) return;
    await _update(_data.copyWith(slots: [..._data.slots, slot]));
  }

  Future<void> removeSlot(AutoScheduleSlot slot) async {
    await _update(_data.copyWith(
      slots: _data.slots.where((s) => s.id != slot.id).toList(),
    ));
  }

  /// Next free auto-schedule instant, or null when no slots exist.
  DateTime? nextAutoSlot() {
    final occupied = QueueLogic.sortQueue(_data.posts)
        .map((p) => p.scheduledAt!)
        .toList();
    return QueueLogic.nextAutoScheduleSlot(
      _data.slots,
      from: DateTime.now(),
      occupied: occupied,
    );
  }

  // --- Accounts / templates / hashtag sets ---------------------------

  Future<void> setAccountLabel(SocialPlatform platform, String label) async {
    final accounts = _data.accounts
        .map((a) =>
            a.platform == platform ? a.copyWith(displayName: label) : a)
        .toList();
    await _update(_data.copyWith(accounts: accounts));
  }

  Future<void> addTemplate(CaptionTemplate template) async {
    await _update(
        _data.copyWith(templates: [..._data.templates, template]));
  }

  Future<void> deleteTemplate(CaptionTemplate template) async {
    await _update(_data.copyWith(
      templates:
          _data.templates.where((t) => t.id != template.id).toList(),
    ));
  }

  Future<void> addHashtagSet(HashtagSet set) async {
    await _update(
        _data.copyWith(hashtagSets: [..._data.hashtagSets, set]));
  }

  Future<void> deleteHashtagSet(HashtagSet set) async {
    await _update(_data.copyWith(
      hashtagSets:
          _data.hashtagSets.where((h) => h.id != set.id).toList(),
    ));
  }
}
