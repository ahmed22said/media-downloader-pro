import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/scheduler_entities.dart';
import 'compose_post_screen.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';
import 'scheduler_widgets.dart';

class DraftsScreen extends ConsumerWidget {
  const DraftsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final drafts = [...data.drafts]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (drafts.isEmpty) {
      return SchedulerEmpty(
          icon: Icons.drafts_rounded, message: s.draftsEmpty);
    }
    final controller = ref.read(schedulerDataProvider.notifier);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: drafts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final draft = drafts[i];
        return PostCard(
          caption: draft.caption,
          platforms: draft.targetPlatforms,
          mediaCount: draft.mediaPaths.length,
          when: draft.updatedAt,
          recurrence: draft.recurrence,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ComposePostScreen(existingDraft: draft),
            ),
          ),
          actions: [
            IconButton(
              tooltip: s.schedule,
              icon: const Icon(Icons.schedule_rounded),
              onPressed: () async {
                final at = await pickDateTime(context);
                if (at == null) return;
                await controller.upsertPost(
                  draft.toScheduledPost(at),
                  reminderTitle: s.reminderTitle,
                );
                await controller.deleteDraft(draft);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        '${s.scheduled} • ${formatDateTime(context, at)}'),
                  ));
                }
              },
            ),
            IconButton(
              tooltip: s.edit,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ComposePostScreen(existingDraft: draft),
                ),
              ),
            ),
            IconButton(
              tooltip: s.duplicate,
              icon: const Icon(Icons.copy_all_rounded),
              onPressed: () => controller.upsertDraft(
                draft.copyWith(
                  id: newSchedulerId(),
                  updatedAt: DateTime.now(),
                ),
              ),
            ),
            IconButton(
              tooltip: s.delete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => controller.deleteDraft(draft),
            ),
          ],
        );
      },
    );
  }
}
