import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/features/scheduler/presentation/compose_post_screen.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/player_screens.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';

/// One download row with progress, speed/ETA and status-appropriate actions.
class TaskTile extends ConsumerWidget {
  const TaskTile({super.key, required this.task, this.compact = false});
  final DownloadTask task;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final repo = ref.watch(downloadRepositoryProvider);
    final title = displayTitle(task, ref.watch(titleOverridesProvider));
    final isActive = task.status == DownloadStatus.downloading ||
        task.status == DownloadStatus.paused ||
        task.status == DownloadStatus.queued;

    Future<void> delete() async {
      final deleteFile = await confirmDelete(context);
      if (deleteFile == null) return;
      await repo.delete(task.id, deleteFile: deleteFile);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.deleted)));
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isAudioFile(task.filePath)
                        ? Icons.music_note_rounded
                        : Icons.movie_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          StatusChip(status: task.status),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              task.totalBytes == null
                                  ? formatBytes(task.downloadedBytes)
                                  : '${formatBytes(task.downloadedBytes)} / ${formatBytes(task.totalBytes)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (task.status == DownloadStatus.failed &&
                          task.errorMessage != null) ...[
                        const SizedBox(height: 4),
                        Text(task.errorMessage!,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.redAccent)),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    task.isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: task.isFavorite ? Colors.redAccent : null,
                  ),
                  onPressed: () => repo.toggleFavorite(task.id),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) async {
                    switch (action) {
                      case 'open':
                        openTask(context, task, title);
                      case 'openExternal':
                        await openTaskFileExternal(context, task);
                      case 'share':
                        await shareTaskFile(context, task);
                      case 'schedule':
                        if (task.filePath != null && context.mounted) {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ComposePostScreen(
                                initialMediaPath: task.filePath,
                                initialCaption: title,
                              ),
                            ),
                          );
                        }
                      case 'delete':
                        await delete();
                    }
                  },
                  itemBuilder: (context) => [
                    if (task.status == DownloadStatus.completed) ...[
                      PopupMenuItem(value: 'open', child: Text(l10n.open)),
                      PopupMenuItem(
                          value: 'openExternal',
                          child: Text('${l10n.open} ↗')),
                      PopupMenuItem(value: 'share', child: Text(l10n.share)),
                      PopupMenuItem(
                        value: 'schedule',
                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'جدولة نشر'
                              : 'Schedule post',
                        ),
                      ),
                    ],
                    PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
                  ],
                ),
              ],
            ),
            if (isActive) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: task.progress.clamp(0.0, 1.0),
                  minHeight: 7,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Text('${(task.progress.clamp(0.0, 1.0) * 100).toStringAsFixed(0)}%'),
                  if (task.status == DownloadStatus.downloading) ...[
                    const SizedBox(width: 12),
                    Text('${formatBytes(task.speedBytesPerSec)}/s'),
                    if (task.eta != null) ...[
                      const SizedBox(width: 12),
                      Text('${l10n.eta} ${formatDuration(task.eta)}'),
                    ],
                  ],
                ],
              ),
            ],
            if (!compact) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (task.status == DownloadStatus.downloading)
                    OutlinedButton.icon(
                      onPressed: () => repo.pause(task.id),
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: Text(l10n.pause),
                    ),
                  if (task.status == DownloadStatus.paused)
                    FilledButton.icon(
                      onPressed: () => repo.resume(task.id),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(l10n.resume),
                    ),
                  if (isActive)
                    OutlinedButton.icon(
                      onPressed: () => repo.cancel(task.id),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: Text(l10n.cancel),
                    ),
                  if (task.status == DownloadStatus.failed ||
                      task.status == DownloadStatus.canceled)
                    FilledButton.icon(
                      onPressed: () => repo.retry(task.id),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(l10n.retry),
                    ),
                  if (task.status == DownloadStatus.completed) ...[
                    FilledButton.icon(
                      onPressed: () => openTask(context, task, title),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(l10n.play),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => shareTaskFile(context, task),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: Text(l10n.share),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
