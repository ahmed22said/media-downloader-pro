import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/queue_logic.dart';
import '../domain/scheduler_entities.dart';
import 'compose_post_screen.dart';
import 'publish_sheet.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';
import 'scheduler_widgets.dart';

class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final now = DateTime.now();
    final due = QueueLogic.duePosts(data.posts, now: now);
    final upcoming = QueueLogic.sortQueue(data.posts)
        .where((p) => p.scheduledAt!.isAfter(now))
        .toList();
    if (due.isEmpty && upcoming.isEmpty) {
      return SchedulerEmpty(
          icon: Icons.schedule_rounded, message: s.queueEmpty);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (due.isNotEmpty) ...[
          _SectionHeader(s.dueNow),
          for (final post in due) ...[
            _QueueCard(post: post, isDue: true),
            const SizedBox(height: 10),
          ],
        ],
        if (upcoming.isNotEmpty) ...[
          _SectionHeader(s.upcoming),
          for (final post in upcoming) ...[
            _QueueCard(post: post, isDue: false),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        child:
            Text(title, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _QueueCard extends ConsumerWidget {
  const _QueueCard({required this.post, required this.isDue});
  final ScheduledPost post;
  final bool isDue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final controller = ref.read(schedulerDataProvider.notifier);
    return PostCard(
      caption: post.caption,
      platforms: post.targetPlatforms,
      mediaCount: post.mediaPaths.length,
      when: post.scheduledAt,
      status: post.status,
      recurrence: post.recurrence,
      onTap: () => showPublishSheet(context, post),
      actions: [
        IconButton(
          tooltip: s.publish,
          icon: Icon(Icons.send_rounded,
              color: isDue ? Theme.of(context).colorScheme.primary : null),
          onPressed: () => showPublishSheet(context, post),
        ),
        IconButton(
          tooltip: s.edit,
          icon: const Icon(Icons.edit_rounded),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ComposePostScreen(existingPost: post),
            ),
          ),
        ),
        IconButton(
          tooltip: s.duplicate,
          icon: const Icon(Icons.copy_all_rounded),
          onPressed: () async {
            final at = await pickDateTime(context,
                initial: DateTime.now().add(const Duration(days: 1)));
            if (at == null) return;
            await controller.upsertPost(
              post.copyWith(
                id: newSchedulerId(),
                scheduledAt: at,
                status: PostStatus.queued,
                createdAt: DateTime.now(),
              ),
              reminderTitle: s.reminderTitle,
            );
          },
        ),
        IconButton(
          tooltip: s.reschedule,
          icon: const Icon(Icons.event_repeat_rounded),
          onPressed: () async {
            final at =
                await pickDateTime(context, initial: post.scheduledAt);
            if (at == null) return;
            await controller.upsertPost(
              post.copyWith(scheduledAt: at, status: PostStatus.queued),
              reminderTitle: s.reminderTitle,
            );
          },
        ),
        IconButton(
          tooltip: s.cancelPost,
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () => controller.deletePost(post),
        ),
      ],
    );
  }
}
