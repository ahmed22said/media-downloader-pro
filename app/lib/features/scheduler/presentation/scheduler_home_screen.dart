import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/queue_logic.dart';
import 'accounts_screen.dart';
import 'analytics_screen.dart';
import 'auto_schedule_slots_screen.dart';
import 'calendar_screen.dart';
import 'compose_post_screen.dart';
import 'drafts_screen.dart';
import 'queue_screen.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';

/// Entry point for the social scheduler module. The coordinator wires
/// this into navigation (e.g. a bottom-nav tab or a home card):
///
/// ```dart
/// import 'package:media_downloader_pro/features/scheduler/presentation/scheduler_home_screen.dart';
/// const SchedulerHomeScreen()
/// ```
///
/// Downloads/library can send media straight to compose via
/// `ComposePostScreen(initialMediaPath: path, initialCaption: title)`.
class SchedulerHomeScreen extends ConsumerWidget {
  const SchedulerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    final dueCount = data == null
        ? 0
        : QueueLogic.duePosts(data.posts, now: DateTime.now()).length;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.title),
          actions: [
            IconButton(
              tooltip: s.autoScheduleSlots,
              icon: const Icon(Icons.auto_mode_rounded),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AutoScheduleSlotsScreen(),
                ),
              ),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(
                icon: Badge(
                  isLabelVisible: dueCount > 0,
                  label: Text('$dueCount'),
                  child: const Icon(Icons.schedule_rounded),
                ),
                text: s.queue,
              ),
              Tab(icon: const Icon(Icons.calendar_month_rounded),
                  text: s.calendar),
              Tab(icon: const Icon(Icons.drafts_rounded), text: s.drafts),
              Tab(icon: const Icon(Icons.people_rounded),
                  text: s.accounts),
              Tab(icon: const Icon(Icons.bar_chart_rounded),
                  text: s.analytics),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            QueueScreen(),
            CalendarScreen(),
            DraftsScreen(),
            AccountsScreen(),
            AnalyticsScreen(),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ComposePostScreen()),
          ),
          icon: const Icon(Icons.edit_rounded),
          label: Text(s.compose),
        ),
      ),
    );
  }
}
