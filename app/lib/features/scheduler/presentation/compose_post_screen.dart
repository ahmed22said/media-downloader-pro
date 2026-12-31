import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/presentation/providers.dart';

import '../data/ai_caption_service.dart';
import '../data/scheduler_repository.dart';
import '../domain/queue_logic.dart';
import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';
import 'publish_sheet.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';
import 'scheduler_widgets.dart';

/// Compose / edit a post. Downloads & library can push this with
/// [initialMediaPath]/[initialCaption] for one-tap scheduling.
class ComposePostScreen extends ConsumerStatefulWidget {
  const ComposePostScreen({
    super.key,
    this.initialMediaPath,
    this.initialCaption,
    this.existingPost,
    this.existingDraft,
  });

  final String? initialMediaPath;
  final String? initialCaption;
  final ScheduledPost? existingPost;
  final Draft? existingDraft;

  @override
  ConsumerState<ComposePostScreen> createState() => _ComposePostScreenState();
}

class _ComposePostScreenState extends ConsumerState<ComposePostScreen> {
  late final TextEditingController _caption;
  final Map<SocialPlatform, TextEditingController> _overrides = {};
  final Set<SocialPlatform> _platforms = {};
  final List<String> _media = [];
  Recurrence _recurrence = Recurrence.none;
  bool _showOverrides = false;
  bool _aiBusy = false;

  @override
  void initState() {
    super.initState();
    final post = widget.existingPost;
    final draft = widget.existingDraft;
    _caption = TextEditingController(
      text: post?.caption ?? draft?.caption ?? widget.initialCaption ?? '',
    );
    _platforms.addAll(
        post?.targetPlatforms ?? draft?.targetPlatforms ?? const []);
    _media.addAll(post?.mediaPaths ?? draft?.mediaPaths ?? const []);
    if (widget.initialMediaPath != null &&
        !_media.contains(widget.initialMediaPath)) {
      _media.add(widget.initialMediaPath!);
    }
    _recurrence = post?.recurrence ?? draft?.recurrence ?? Recurrence.none;
    final overrides = post?.captionOverrides ?? draft?.captionOverrides ?? {};
    overrides.forEach((p, text) {
      _overrides[p] = TextEditingController(text: text)
        ..addListener(_refresh);
    });
    if (overrides.isNotEmpty) _showOverrides = true;
    _caption.addListener(_refresh);
  }

  @override
  void dispose() {
    _caption.dispose();
    for (final c in _overrides.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  TextEditingController _overrideController(SocialPlatform p) =>
      _overrides.putIfAbsent(p, () {
        final c = TextEditingController();
        c.addListener(_refresh);
        return c;
      });

  Map<SocialPlatform, String> get _overrideMap => {
        for (final e in _overrides.entries)
          if (_platforms.contains(e.key) && e.value.text.trim().isNotEmpty)
            e.key: e.value.text,
      };

  Map<SocialPlatform, int> get _overLimit => CaptionValidator.overLimit(
        caption: _caption.text,
        targets: _platforms,
        overrides: _overrideMap,
      );

  bool _validate({required bool needPlatform}) {
    final s = context.sl10n;
    String? error;
    if (needPlatform && _platforms.isEmpty) {
      error = s.selectPlatformFirst;
    } else if (_caption.text.trim().isEmpty && _media.isEmpty) {
      error = s.captionEmpty;
    } else if (_overLimit.isNotEmpty) {
      error = s.overLimitWarning;
    }
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return false;
    }
    return true;
  }

  ScheduledPost _buildPost(DateTime at) {
    final existing = widget.existingPost;
    return ScheduledPost(
      id: existing?.id ?? newSchedulerId(),
      caption: _caption.text,
      mediaPaths: List.of(_media),
      targetPlatforms: _platforms.toList(),
      captionOverrides: _overrideMap,
      scheduledAt: at,
      status: PostStatus.queued,
      recurrence: _recurrence,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
  }

  Future<void> _saveDraft() async {
    if (!_validate(needPlatform: false)) return;
    final now = DateTime.now();
    final existing = widget.existingDraft;
    await ref.read(schedulerDataProvider.notifier).upsertDraft(
          Draft(
            id: existing?.id ?? newSchedulerId(),
            caption: _caption.text,
            mediaPaths: List.of(_media),
            targetPlatforms: _platforms.toList(),
            captionOverrides: _overrideMap,
            recurrence: _recurrence,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.sl10n.draftSaved)));
      Navigator.pop(context);
    }
  }

  Future<void> _scheduleAt(DateTime at) async {
    final post = _buildPost(at);
    await ref.read(schedulerDataProvider.notifier).upsertPost(
          post,
          reminderTitle: context.sl10n.reminderTitle,
        );
    // Scheduling a draft consumes it.
    final draft = widget.existingDraft;
    if (draft != null) {
      await ref.read(schedulerDataProvider.notifier).deleteDraft(draft);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            '${context.sl10n.scheduled} • ${formatDateTime(context, at)}'),
      ));
      Navigator.pop(context);
    }
  }

  Future<void> _pickSchedule() async {
    if (!_validate(needPlatform: true)) return;
    final at = await pickDateTime(context,
        initial: widget.existingPost?.scheduledAt);
    if (at != null && mounted) await _scheduleAt(at);
  }

  Future<void> _autoSchedule() async {
    if (!_validate(needPlatform: true)) return;
    final at = ref.read(schedulerDataProvider.notifier).nextAutoSlot();
    if (at == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.sl10n.noSlots)));
      }
      return;
    }
    await _scheduleAt(at);
  }

  Future<void> _publishNow() async {
    if (!_validate(needPlatform: true)) return;
    final post = _buildPost(DateTime.now());
    await ref.read(schedulerDataProvider.notifier).upsertPost(
          post,
          reminderTitle: context.sl10n.reminderTitle,
        );
    if (mounted) {
      await showPublishSheet(context, post);
      if (mounted) Navigator.pop(context);
    }
  }

  void _insertIntoCaption(String text) {
    final current = _caption.text;
    final sep = current.isEmpty || current.endsWith('\n') ? '' : '\n';
    _caption.text = '$current$sep$text';
    _caption.selection =
        TextSelection.collapsed(offset: _caption.text.length);
  }

  Future<void> _pickFromLibrary() async {
    final s = context.sl10n;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final tasks = ref.watch(downloadTasksProvider);
          return SafeArea(
            child: tasks.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => Padding(
                padding: const EdgeInsets.all(32),
                child: Text(s.noDownloads),
              ),
              data: (list) {
                final done = list
                    .where((t) =>
                        t.status == DownloadStatus.completed &&
                        (t.filePath?.isNotEmpty ?? false))
                    .toList();
                if (done.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(s.noDownloads),
                  );
                }
                return ListView(
                  shrinkWrap: true,
                  children: [
                    for (final task in done)
                      ListTile(
                        leading: const Icon(Icons.insert_drive_file_rounded),
                        title: Text(task.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(task.filePath!,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: _media.contains(task.filePath)
                            ? const Icon(Icons.check_circle_rounded)
                            : null,
                        onTap: () {
                          setState(() {
                            if (!_media.contains(task.filePath)) {
                              _media.add(task.filePath!);
                            }
                          });
                          Navigator.pop(sheetContext);
                        },
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _addByPath() async {
    final s = context.sl10n;
    final controller = TextEditingController();
    final path = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.addByPath),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: s.filePathHint),
          textDirection: TextDirection.ltr,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(s.add),
          ),
        ],
      ),
    );
    if (path != null && path.isNotEmpty && !_media.contains(path)) {
      setState(() => _media.add(path));
    }
  }

  Future<void> _aiCaption() async {
    final s = context.sl10n;
    if (!AiCaptionService.isConfigured) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(s.aiCaption),
          content: Text(s.aiNotConfigured),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(s.close),
            ),
          ],
        ),
      );
      return;
    }
    final controller = TextEditingController(text: _caption.text);
    final topic = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.aiCaption),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: s.aiTopicHint),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(s.generate),
          ),
        ],
      ),
    );
    if (topic == null || topic.isEmpty || !mounted) return;
    setState(() => _aiBusy = true);
    try {
      final result = await AiCaptionService()
          .suggestCaption(topic: topic, arabic: s.isArabic);
      if (mounted) {
        _caption.text = result;
        _caption.selection =
            TextSelection.collapsed(offset: result.length);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.aiFailed)));
      }
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    final over = _overLimit;
    return Scaffold(
      appBar: AppBar(title: Text(s.compose)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(
            controller: _caption,
            maxLines: 6,
            minLines: 3,
            decoration: InputDecoration(hintText: s.captionHint),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: _aiBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(s.aiCaption),
                onPressed: _aiBusy ? null : _aiCaption,
              ),
              ActionChip(
                avatar: const Icon(Icons.description_rounded, size: 18),
                label: Text(s.templates),
                onPressed: () => _showTemplatesSheet(data),
              ),
              ActionChip(
                avatar: const Icon(Icons.tag_rounded, size: 18),
                label: Text(s.hashtagSets),
                onPressed: () => _showHashtagsSheet(data),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(s.platforms, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in SocialPlatform.values)
                FilterChip(
                  avatar: Icon(socialPlatformIcon(p), size: 18),
                  label: Text(p.displayName),
                  selected: _platforms.contains(p),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _platforms.add(p);
                    } else {
                      _platforms.remove(p);
                    }
                  }),
                ),
            ],
          ),
          if (_platforms.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final p in SocialPlatform.values.where(_platforms.contains))
              _CharCountRow(
                platform: p,
                text: _overrideMap[p] ?? _caption.text,
                isOver: over.containsKey(p),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.customizePerPlatform),
              value: _showOverrides,
              onChanged: (v) => setState(() => _showOverrides = v),
            ),
            if (_showOverrides)
              for (final p in SocialPlatform.values.where(_platforms.contains))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _overrideController(p),
                    maxLines: 4,
                    minLines: 2,
                    decoration: InputDecoration(
                      labelText: p.displayName,
                      hintText: s.useMainCaption,
                      prefixIcon: Icon(socialPlatformIcon(p)),
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 8),
          Text(s.media, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_media.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final path in _media)
                  InputChip(
                    avatar: const Icon(Icons.attach_file_rounded, size: 16),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(path.split('/').last,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    onDeleted: () => setState(() => _media.remove(path)),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickFromLibrary,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(s.addFromLibrary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _addByPath,
                  icon: const Icon(Icons.folder_open_rounded),
                  label: Text(s.addByPath),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<Recurrence>(
            value: _recurrence,
            decoration: InputDecoration(
              labelText: s.recurrence,
              prefixIcon: const Icon(Icons.repeat_rounded),
            ),
            items: [
              DropdownMenuItem(
                  value: Recurrence.none, child: Text(s.recurrenceNone)),
              DropdownMenuItem(
                  value: Recurrence.daily, child: Text(s.recurrenceDaily)),
              DropdownMenuItem(
                  value: Recurrence.weekly, child: Text(s.recurrenceWeekly)),
              DropdownMenuItem(
                  value: Recurrence.monthly,
                  child: Text(s.recurrenceMonthly)),
            ],
            onChanged: (v) =>
                setState(() => _recurrence = v ?? Recurrence.none),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _pickSchedule,
            icon: const Icon(Icons.schedule_rounded),
            label: Text(s.schedule),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _autoSchedule,
                  icon: const Icon(Icons.auto_mode_rounded),
                  label: Text(s.autoSchedule),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _publishNow,
                  icon: const Icon(Icons.send_rounded),
                  label: Text(s.publishNow),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _saveDraft,
            icon: const Icon(Icons.drafts_rounded),
            label: Text(s.saveDraft),
          ),
        ],
      ),
    );
  }

  void _showTemplatesSheet(SchedulerData? data) {
    final s = context.sl10n;
    final templates = data?.templates ?? const <CaptionTemplate>[];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            ListTile(
              leading: const Icon(Icons.add_rounded),
              title: Text(s.newTemplate),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _createTemplate();
              },
            ),
            for (final t in templates)
              ListTile(
                title: Text(t.name),
                subtitle:
                    Text(t.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () {
                    ref
                        .read(schedulerDataProvider.notifier)
                        .deleteTemplate(t);
                    Navigator.pop(sheetContext);
                  },
                ),
                onTap: () {
                  _insertIntoCaption(t.body);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _createTemplate() async {
    final s = context.sl10n;
    final name = TextEditingController();
    final body = TextEditingController(text: _caption.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.newTemplate),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: name,
                decoration: InputDecoration(labelText: s.name)),
            const SizedBox(height: 10),
            TextField(
              controller: body,
              maxLines: 4,
              decoration: InputDecoration(labelText: s.templateBody),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(s.save)),
        ],
      ),
    );
    if (ok == true && body.text.trim().isNotEmpty) {
      await ref.read(schedulerDataProvider.notifier).addTemplate(
            CaptionTemplate(
              id: newSchedulerId(),
              name: name.text.trim().isEmpty
                  ? body.text.trim().split('\n').first
                  : name.text.trim(),
              body: body.text,
            ),
          );
    }
  }

  void _showHashtagsSheet(SchedulerData? data) {
    final s = context.sl10n;
    final sets = data?.hashtagSets ?? const <HashtagSet>[];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            ListTile(
              leading: const Icon(Icons.add_rounded),
              title: Text(s.newHashtagSet),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _createHashtagSet();
              },
            ),
            for (final set in sets)
              ListTile(
                title: Text(set.name),
                subtitle: Text(set.insertText,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () {
                    ref
                        .read(schedulerDataProvider.notifier)
                        .deleteHashtagSet(set);
                    Navigator.pop(sheetContext);
                  },
                ),
                onTap: () {
                  _insertIntoCaption(set.insertText);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _createHashtagSet() async {
    final s = context.sl10n;
    final name = TextEditingController();
    final tags = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.newHashtagSet),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: name,
                decoration: InputDecoration(labelText: s.name)),
            const SizedBox(height: 10),
            TextField(
              controller: tags,
              maxLines: 3,
              decoration: InputDecoration(hintText: s.hashtagsHint),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(s.save)),
        ],
      ),
    );
    if (ok == true && tags.text.trim().isNotEmpty) {
      final list = tags.text
          .split(RegExp(r'[\s,]+'))
          .where((t) => t.isNotEmpty)
          .toList();
      await ref.read(schedulerDataProvider.notifier).addHashtagSet(
            HashtagSet(
              id: newSchedulerId(),
              name: name.text.trim().isEmpty ? list.first : name.text.trim(),
              hashtags: list,
            ),
          );
    }
  }
}

class _CharCountRow extends StatelessWidget {
  const _CharCountRow({
    required this.platform,
    required this.text,
    required this.isOver,
  });

  final SocialPlatform platform;
  final String text;
  final bool isOver;

  @override
  Widget build(BuildContext context) {
    final s = context.sl10n;
    final count = CaptionValidator.charCount(text);
    final limit = platform.captionLimit;
    final note = s.isArabic ? platform.limitNoteAr : platform.limitNoteEn;
    final color = isOver
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(socialPlatformIcon(platform), size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              note == null
                  ? platform.displayName
                  : '${platform.displayName} — $note',
              style: TextStyle(color: color, fontSize: 12.5),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isOver
                ? '$count/$limit (${s.overBy} ${count - limit})'
                : '$count/$limit',
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: isOver ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
