import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/domain/entities/platform_type.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/theme/app_theme.dart';

String formatBytes(num? bytes) {
  if (bytes == null) return '—';
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes / 1024;
  var unit = units.first;
  for (final u in units) {
    unit = u;
    if (value < 1024) break;
    value /= 1024;
  }
  return '${value.toStringAsFixed(value >= 100 ? 0 : 1)} $unit';
}

String formatDuration(Duration? d) {
  if (d == null) return '—';
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

const videoExtensions = {'.mp4', '.mkv', '.webm', '.mov', '.avi', '.m4v', '.3gp'};
const audioExtensions = {'.mp3', '.m4a', '.aac', '.ogg', '.opus', '.wav', '.flac'};

String fileExtension(String? path) {
  if (path == null) return '';
  final dot = path.lastIndexOf('.');
  return dot < 0 ? '' : path.substring(dot).toLowerCase();
}

bool isVideoFile(String? path) => videoExtensions.contains(fileExtension(path));
bool isAudioFile(String? path) => audioExtensions.contains(fileExtension(path));

IconData platformIcon(PlatformType platform) => switch (platform) {
      PlatformType.tiktok => Icons.music_note_rounded,
      PlatformType.instagram => Icons.camera_alt_rounded,
      PlatformType.facebook => Icons.facebook_rounded,
      PlatformType.youtube => Icons.play_circle_fill_rounded,
      PlatformType.x => Icons.alternate_email_rounded,
      PlatformType.pinterest => Icons.push_pin_rounded,
      PlatformType.reddit => Icons.forum_rounded,
      PlatformType.vimeo => Icons.ondemand_video_rounded,
      PlatformType.dailymotion => Icons.smart_display_rounded,
      PlatformType.twitch => Icons.sports_esports_rounded,
      PlatformType.soundcloud => Icons.cloud_rounded,
      PlatformType.telegram => Icons.send_rounded,
      PlatformType.threads => Icons.tag_rounded,
      PlatformType.directUrl => Icons.link_rounded,
      PlatformType.unknown => Icons.language_rounded,
    };

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.hint});
  final IconData icon;
  final String message;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: muted),
            const SizedBox(height: 14),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!, textAlign: TextAlign.center, style: TextStyle(color: muted)),
            ],
          ],
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final DownloadStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      DownloadStatus.completed => Colors.green,
      DownloadStatus.failed => Colors.redAccent,
      DownloadStatus.downloading => AppColors.electricBlue,
      DownloadStatus.paused => Colors.orange,
      DownloadStatus.queued => Colors.blueGrey,
      DownloadStatus.canceled => Colors.grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.l10n.statusLabel(status.name),
        style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Share a downloaded file, with an honest message if it is gone.
Future<void> shareTaskFile(BuildContext context, DownloadTask task) async {
  final path = task.filePath;
  if (path == null || !await File(path).exists()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.fileNotFound)));
    }
    return;
  }
  await Share.shareXFiles([XFile(path)], text: task.title);
}

/// Open with an external app (used for non-media files / "open externally").
Future<void> openTaskFileExternal(BuildContext context, DownloadTask task) async {
  final path = task.filePath;
  if (path == null || !await File(path).exists()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.fileNotFound)));
    }
    return;
  }
  final result = await OpenFilex.open(path);
  if (result.type != ResultType.done && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }
}

/// Confirm-delete dialog; returns null if canceled, otherwise whether the
/// file itself should also be deleted.
Future<bool?> confirmDelete(BuildContext context, {bool offerFileDelete = true}) {
  var deleteFile = true;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(context.l10n.deleteConfirm),
        content: offerFileDelete
            ? CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: deleteFile,
                onChanged: (v) => setState(() => deleteFile = v ?? true),
                title: Text(context.l10n.deleteFileToo),
              )
            : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, deleteFile),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    ),
  );
}
