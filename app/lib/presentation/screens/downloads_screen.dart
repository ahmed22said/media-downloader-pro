import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';
import 'package:media_downloader_pro/presentation/widgets/task_tile.dart';

/// Active downloads + history (completed / failed / canceled).
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(downloadTasksProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.downloads),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.active),
              Tab(text: l10n.history),
            ],
          ),
        ),
        body: tasksAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) =>
              EmptyState(icon: Icons.error_outline_rounded, message: '$e'),
          data: (tasks) {
            final sorted = [...tasks]
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            final active = sorted
                .where((t) =>
                    t.status == DownloadStatus.queued ||
                    t.status == DownloadStatus.downloading ||
                    t.status == DownloadStatus.paused)
                .toList();
            final history = sorted
                .where((t) =>
                    t.status == DownloadStatus.completed ||
                    t.status == DownloadStatus.failed ||
                    t.status == DownloadStatus.canceled)
                .toList();
            return TabBarView(
              children: [
                _TaskList(tasks: active),
                _TaskList(tasks: history),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks});
  final List<DownloadTask> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return EmptyState(
        icon: Icons.download_rounded,
        message: context.l10n.noDownloadsYet,
        hint: context.l10n.noDownloadsHint,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => TaskTile(task: tasks[i]),
    );
  }
}
