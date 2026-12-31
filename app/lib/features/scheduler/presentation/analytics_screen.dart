import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/queue_logic.dart';
import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';

/// Analytics: platform numbers only ever come from connected official
/// APIs. With none connected this is an honest empty state plus
/// clearly-labelled local activity counts from this device.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final connected = data.accounts
        .where((a) => a.connectionStatus == ConnectionStatus.connected)
        .toList();
    final scheduled = QueueLogic.sortQueue(data.posts).length;
    final published = data.posts
        .where((p) => p.status == PostStatus.publishedManually)
        .length;
    final due =
        QueueLogic.duePosts(data.posts, now: DateTime.now()).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(s.localActivity,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.7,
          children: [
            _StatCard(label: s.statScheduled, value: scheduled),
            _StatCard(label: s.statDue, value: due),
            _StatCard(label: s.statPublished, value: published),
            _StatCard(label: s.statDrafts, value: data.drafts.length),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  size: 48,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(s.analyticsEmptyTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  connected.isEmpty
                      ? s.analyticsEmptyBody
                      : (s.isArabic
                          ? 'الحسابات المتصلة: ${connected.map((a) => a.platform.displayName).join('، ')}. جلب الإحصائيات من الواجهات الرسمية غير منفذ بعد، لذا لا نعرض أرقامًا.'
                          : 'Connected: ${connected.map((a) => a.platform.displayName).join(', ')}. Fetching stats from the official APIs is not implemented yet, so no numbers are shown.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color:
                          Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$value',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
