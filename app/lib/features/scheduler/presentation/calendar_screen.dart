import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/queue_logic.dart';
import 'publish_sheet.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';
import 'scheduler_widgets.dart';

/// Month calendar built with GridView; days with posts show a marker,
/// tapping a day lists that day's posts below.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _month;
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final firstOfMonth = _month;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // Monday-first grid: leading blanks before day 1.
    final leading = firstOfMonth.weekday - DateTime.monday;
    final cellCount = leading + daysInMonth;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedPosts = QueueLogic.postsOnDay(data.posts, _selected);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: () => _shiftMonth(-1),
            ),
            Expanded(
              child: Text(
                '${s.monthNames[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: () => _shiftMonth(1),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final name in s.weekdayShort)
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
          ),
          itemCount: cellCount,
          itemBuilder: (context, index) {
            if (index < leading) return const SizedBox.shrink();
            final day = DateTime(
                _month.year, _month.month, index - leading + 1);
            final count = QueueLogic.postsOnDay(data.posts, day).length;
            final isSelected = day == _selected;
            final isToday = day == today;
            final scheme = Theme.of(context).colorScheme;
            return InkWell(
              onTap: () => setState(() => _selected = day),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected
                      ? scheme.primary.withValues(alpha: 0.18)
                      : null,
                  border: Border.all(
                    color: isToday
                        ? scheme.primary
                        : scheme.outlineVariant.withValues(alpha: 0.4),
                    width: isToday ? 1.6 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        fontWeight:
                            isToday ? FontWeight.w800 : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (count > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 14),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          formatDateTime(context,
              DateTime(_selected.year, _selected.month, _selected.day)),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        if (selectedPosts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              s.noPostsThisDay,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          )
        else
          for (final post in selectedPosts) ...[
            PostCard(
              caption: post.caption,
              platforms: post.targetPlatforms,
              mediaCount: post.mediaPaths.length,
              when: post.scheduledAt,
              status: post.status,
              recurrence: post.recurrence,
              onTap: () => showPublishSheet(context, post),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}
