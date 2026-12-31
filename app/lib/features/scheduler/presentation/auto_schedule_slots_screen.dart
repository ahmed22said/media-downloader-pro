import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/scheduler_entities.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';

class AutoScheduleSlotsScreen extends ConsumerWidget {
  const AutoScheduleSlotsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    final slots = [...(data?.slots ?? const <AutoScheduleSlot>[])]
      ..sort((a, b) {
        final byDay = a.weekday.compareTo(b.weekday);
        if (byDay != 0) return byDay;
        return (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute);
      });
    return Scaffold(
      appBar: AppBar(title: Text(s.autoScheduleSlots)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            s.autoScheduleSlotsHint,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          if (slots.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(s.noSlots, textAlign: TextAlign.center),
            )
          else
            for (final slot in slots) ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.schedule_rounded),
                  title: Text(
                    '${s.weekdayNames[slot.weekday - 1]} • '
                    '${slot.hour.toString().padLeft(2, '0')}:${slot.minute.toString().padLeft(2, '0')}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => ref
                        .read(schedulerDataProvider.notifier)
                        .removeSlot(slot),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _addSlot(context, ref),
            icon: const Icon(Icons.add_rounded),
            label: Text(s.addSlot),
          ),
        ],
      ),
    );
  }

  Future<void> _addSlot(BuildContext context, WidgetRef ref) async {
    final s = context.sl10n;
    var weekday = DateTime.monday;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(s.addSlot),
          content: DropdownButton<int>(
            value: weekday,
            isExpanded: true,
            items: [
              for (var d = 1; d <= 7; d++)
                DropdownMenuItem(
                    value: d, child: Text(s.weekdayNames[d - 1])),
            ],
            onChanged: (v) => setState(() => weekday = v ?? weekday),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, weekday),
              child: Text(s.nextLabel),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (time == null) return;
    await ref.read(schedulerDataProvider.notifier).addSlot(
          AutoScheduleSlot(
            id: newSchedulerId(),
            weekday: picked,
            hour: time.hour,
            minute: time.minute,
          ),
        );
  }
}
