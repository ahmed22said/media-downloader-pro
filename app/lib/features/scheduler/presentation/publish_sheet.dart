import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';
import 'scheduler_widgets.dart';

/// The honest publishing flow: copy the caption, hand media + caption
/// to the target app through the system share sheet (the official
/// route available without connected APIs), then mark published.
Future<void> showPublishSheet(BuildContext context, ScheduledPost post) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PublishSheet(post: post),
  );
}

class _PublishSheet extends ConsumerStatefulWidget {
  const _PublishSheet({required this.post});
  final ScheduledPost post;

  @override
  ConsumerState<_PublishSheet> createState() => _PublishSheetState();
}

class _PublishSheetState extends ConsumerState<_PublishSheet> {
  SocialPlatform? _platform;

  ScheduledPost get post => widget.post;

  String get _caption =>
      _platform == null ? post.caption : post.captionFor(_platform!);

  @override
  void initState() {
    super.initState();
    _platform =
        post.targetPlatforms.isEmpty ? null : post.targetPlatforms.first;
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _caption));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.sl10n.captionCopied)),
      );
    }
  }

  Future<void> _share() async {
    final existing = <XFile>[];
    for (final path in post.mediaPaths) {
      if (await File(path).exists()) existing.add(XFile(path));
    }
    if (existing.isNotEmpty) {
      await Share.shareXFiles(existing, text: _caption);
    } else {
      await Share.share(_caption);
    }
  }

  Future<void> _markPublished() async {
    await ref
        .read(schedulerDataProvider.notifier)
        .markPublished(post, reminderTitle: context.sl10n.reminderTitle);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _snooze() async {
    final at = DateTime.now().add(const Duration(hours: 1));
    await ref.read(schedulerDataProvider.notifier).upsertPost(
          post.copyWith(scheduledAt: at, status: PostStatus.queued),
          reminderTitle: context.sl10n.reminderTitle,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sl10n;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.publish, style: Theme.of(context).textTheme.titleLarge),
            if (post.scheduledAt != null) ...[
              const SizedBox(height: 4),
              Text(formatDateTime(context, post.scheduledAt!),
                  style: TextStyle(color: muted)),
            ],
            if (post.targetPlatforms.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final p in post.targetPlatforms)
                    ChoiceChip(
                      avatar: Icon(socialPlatformIcon(p), size: 16),
                      label: Text(p.displayName),
                      selected: _platform == p,
                      onSelected: (_) => setState(() => _platform = p),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SelectableText(
                _caption.trim().isEmpty
                    ? (s.isArabic ? '(بدون تعليق)' : '(no caption)')
                    : _caption,
              ),
            ),
            if (post.mediaPaths.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${post.mediaPaths.length} ${s.isArabic ? 'ملف وسائط' : 'media file(s)'}',
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _copy,
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(s.copyCaption),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.share_rounded),
                    label: Text(s.shareToPublish),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: _snooze,
                    icon: const Icon(Icons.snooze_rounded),
                    label: Text(s.snoozeHour),
                  ),
                ),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _markPublished,
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(s.markPublished),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(s.publishHonestNote,
                      style: TextStyle(color: muted, fontSize: 12.5)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
