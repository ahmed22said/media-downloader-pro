import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/player_screens.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';

enum _LibraryFilter { all, videos, music, favorites }
enum _LibrarySort { date, name, size }

/// Media library over completed downloads: filter, search, sort,
/// rename (display name), delete, share, info, favorite.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.initialFavoritesOnly = false});
  final bool initialFavoritesOnly;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late _LibraryFilter _filter =
      widget.initialFavoritesOnly ? _LibraryFilter.favorites : _LibraryFilter.all;
  _LibrarySort _sort = _LibrarySort.date;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(downloadTasksProvider);
    final overrides = ref.watch(titleOverridesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.library),
        actions: [
          PopupMenuButton<_LibrarySort>(
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (context) => [
              PopupMenuItem(value: _LibrarySort.date, child: Text(l10n.sortByDate)),
              PopupMenuItem(value: _LibrarySort.name, child: Text(l10n.sortByName)),
              PopupMenuItem(value: _LibrarySort.size, child: Text(l10n.sortBySize)),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: l10n.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                for (final (filter, label, icon) in [
                  (_LibraryFilter.all, l10n.all, Icons.grid_view_rounded),
                  (_LibraryFilter.videos, l10n.videos, Icons.movie_rounded),
                  (_LibraryFilter.music, l10n.music, Icons.music_note_rounded),
                  (_LibraryFilter.favorites, l10n.favorites, Icons.favorite_rounded),
                ]) ...[
                  ChoiceChip(
                    avatar: Icon(icon, size: 17),
                    label: Text(label),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: tasksAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  EmptyState(icon: Icons.error_outline_rounded, message: '$e'),
              data: (tasks) {
                var items = tasks
                    .where((t) => t.status == DownloadStatus.completed)
                    .where((t) => switch (_filter) {
                          _LibraryFilter.all => true,
                          _LibraryFilter.videos => isVideoFile(t.filePath),
                          _LibraryFilter.music => isAudioFile(t.filePath),
                          _LibraryFilter.favorites => t.isFavorite,
                        })
                    .where((t) =>
                        _query.isEmpty ||
                        displayTitle(t, overrides)
                            .toLowerCase()
                            .contains(_query))
                    .toList();
                items.sort((a, b) => switch (_sort) {
                      _LibrarySort.date => b.createdAt.compareTo(a.createdAt),
                      _LibrarySort.name => displayTitle(a, overrides)
                          .toLowerCase()
                          .compareTo(displayTitle(b, overrides).toLowerCase()),
                      _LibrarySort.size => (b.totalBytes ?? b.downloadedBytes)
                          .compareTo(a.totalBytes ?? a.downloadedBytes),
                    });
                if (items.isEmpty) {
                  return EmptyState(
                    icon: Icons.video_library_rounded,
                    message: l10n.noResults,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) =>
                      _LibraryTile(task: items[i], title: displayTitle(items[i], overrides)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryTile extends ConsumerWidget {
  const _LibraryTile({required this.task, required this.title});
  final DownloadTask task;
  final String title;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.rename),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newTitle == null || newTitle.isEmpty || !context.mounted) return;
    await ref.read(titleOverridesProvider.notifier).rename(task.id, newTitle);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.renamed)));
    }
  }

  void _showInfo(BuildContext context) {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.info),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _InfoRow(l10n.size, formatBytes(task.totalBytes ?? task.downloadedBytes)),
              _InfoRow(l10n.date, task.createdAt.toLocal().toString().split('.').first),
              _InfoRow(l10n.source, task.sourceUrl),
              _InfoRow(l10n.path, task.filePath ?? '—'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final repo = ref.watch(downloadRepositoryProvider);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            isAudioFile(task.filePath)
                ? Icons.music_note_rounded
                : Icons.movie_rounded,
          ),
        ),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${formatBytes(task.totalBytes ?? task.downloadedBytes)} • '
          '${task.createdAt.toLocal().toString().split(' ').first}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                  case 'play':
                    openTask(context, task, title);
                  case 'share':
                    await shareTaskFile(context, task);
                  case 'rename':
                    await _rename(context, ref);
                  case 'info':
                    _showInfo(context);
                  case 'delete':
                    final deleteFile = await confirmDelete(context);
                    if (deleteFile == null) return;
                    await repo.delete(task.id, deleteFile: deleteFile);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.deleted)),
                      );
                    }
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(value: 'play', child: Text(l10n.play)),
                PopupMenuItem(value: 'share', child: Text(l10n.share)),
                PopupMenuItem(value: 'rename', child: Text(l10n.rename)),
                PopupMenuItem(value: 'info', child: Text(l10n.info)),
                PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
              ],
            ),
          ],
        ),
        onTap: () => openTask(context, task, title),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              )),
          const SizedBox(height: 2),
          SelectableText(value),
        ],
      ),
    );
  }
}
