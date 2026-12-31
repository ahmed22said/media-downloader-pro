import 'package:flutter/material.dart';

import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';
import 'scheduler_l10n.dart';

IconData socialPlatformIcon(SocialPlatform platform) => switch (platform) {
      SocialPlatform.facebook => Icons.facebook_rounded,
      SocialPlatform.instagram => Icons.camera_alt_rounded,
      SocialPlatform.x => Icons.alternate_email_rounded,
      SocialPlatform.tiktok => Icons.music_note_rounded,
      SocialPlatform.youtube => Icons.play_circle_fill_rounded,
      SocialPlatform.linkedin => Icons.work_rounded,
      SocialPlatform.telegram => Icons.send_rounded,
      SocialPlatform.threads => Icons.tag_rounded,
    };

String formatDateTime(BuildContext context, DateTime dt) {
  final s = context.sl10n;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(dt.year, dt.month, dt.day);
  final time =
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  if (day == today) return '${s.today} $time';
  if (day == today.add(const Duration(days: 1))) {
    return '${s.isArabic ? 'غدًا' : 'Tomorrow'} $time';
  }
  return '${dt.day} ${s.monthNames[dt.month - 1]} ${dt.year} • $time';
}

class PostStatusChip extends StatelessWidget {
  const PostStatusChip({super.key, required this.status});
  final PostStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      PostStatus.draft => Colors.blueGrey,
      PostStatus.queued => Colors.orange,
      PostStatus.reminded => Colors.deepOrange,
      PostStatus.publishedManually => Colors.green,
      PostStatus.failed => Colors.redAccent,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.sl10n.statusLabel(status.name),
        style:
            TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class PlatformIconsRow extends StatelessWidget {
  const PlatformIconsRow({super.key, required this.platforms});
  final List<SocialPlatform> platforms;

  @override
  Widget build(BuildContext context) {
    if (platforms.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in platforms)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Tooltip(
              message: p.displayName,
              child: Icon(socialPlatformIcon(p), size: 18),
            ),
          ),
      ],
    );
  }
}

/// Card summarizing a post/draft. [actions] render as icon buttons.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.caption,
    required this.platforms,
    required this.mediaCount,
    this.when,
    this.status,
    this.recurrence = Recurrence.none,
    this.onTap,
    this.actions = const [],
  });

  final String caption;
  final List<SocialPlatform> platforms;
  final int mediaCount;
  final DateTime? when;
  final PostStatus? status;
  final Recurrence recurrence;
  final VoidCallback? onTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final s = context.sl10n;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  PlatformIconsRow(platforms: platforms),
                  const Spacer(),
                  if (status != null) PostStatusChip(status: status!),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                caption.trim().isEmpty
                    ? (s.isArabic ? '(بدون تعليق)' : '(no caption)')
                    : caption.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (when != null)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.schedule_rounded, size: 16, color: muted),
                      const SizedBox(width: 4),
                      Text(formatDateTime(context, when!),
                          style: TextStyle(color: muted, fontSize: 12.5)),
                    ]),
                  if (mediaCount > 0)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.attach_file_rounded, size: 16, color: muted),
                      const SizedBox(width: 4),
                      Text('$mediaCount',
                          style: TextStyle(color: muted, fontSize: 12.5)),
                    ]),
                  if (recurrence != Recurrence.none)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.repeat_rounded, size: 16, color: muted),
                      const SizedBox(width: 4),
                      Text(
                        switch (recurrence) {
                          Recurrence.daily => s.recurrenceDaily,
                          Recurrence.weekly => s.recurrenceWeekly,
                          Recurrence.monthly => s.recurrenceMonthly,
                          Recurrence.none => '',
                        },
                        style: TextStyle(color: muted, fontSize: 12.5),
                      ),
                    ]),
                ],
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SchedulerEmpty extends StatelessWidget {
  const SchedulerEmpty({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: muted),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

/// Date then time picker; returns null if either is canceled.
Future<DateTime?> pickDateTime(BuildContext context,
    {DateTime? initial}) async {
  final now = DateTime.now();
  final base = initial != null && initial.isAfter(now)
      ? initial
      : now.add(const Duration(hours: 1));
  final date = await showDatePicker(
    context: context,
    initialDate: base,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: DateTime(now.year + 3, now.month, now.day),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(base),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
