import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/core/utils/url_validator.dart';
import 'package:media_downloader_pro/domain/entities/platform_type.dart';
import 'package:media_downloader_pro/domain/repositories/media_repository.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/analysis_screen.dart';
import 'package:media_downloader_pro/presentation/screens/premium_screen.dart';
import 'package:media_downloader_pro/presentation/theme/app_theme.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';
import 'package:media_downloader_pro/presentation/widgets/task_tile.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.onOpenDownloads});
  final VoidCallback onOpenDownloads;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _urlController = TextEditingController();
  static const _shareChannel = MethodChannel('com.mediadownloader.pro/share');

  @override
  void initState() {
    super.initState();
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText' && call.arguments is String) {
        _handleSharedText(call.arguments as String);
      }
    });
    _checkInitialSharedText();
  }

  Future<void> _checkInitialSharedText() async {
    try {
      final text = await _shareChannel.invokeMethod<String>(
        'getInitialSharedText',
      );
      if (text != null && text.trim().isNotEmpty) {
        _handleSharedText(text);
      }
    } on PlatformException {
      // Share channel unavailable (e.g. tests); ignore.
    } on MissingPluginException {
      // Share channel unavailable (e.g. tests); ignore.
    }
  }

  void _handleSharedText(String text) {
    final url = UrlValidator.extractFirstUrl(text) ?? text.trim();
    if (!mounted) return;
    setState(() => _urlController.text = url);
    if (!UrlValidator.isValidHttpUrl(url)) return;
    if (ref.read(settingsProvider).autoShareDownload) {
      unawaited(_downloadShared(url));
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _analyze();
      });
    }
  }

  /// Share → download without another tap: resolve the link on the device and
  /// queue the best quality. Anything that needs a decision (a site that
  /// cannot be read, or a link with nothing downloadable) falls back to the
  /// normal analysis screen instead of failing silently.
  Future<void> _downloadShared(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    messenger.showSnackBar(SnackBar(content: Text(l10n.shareDownloadStarted)));
    final AnalysisResult result;
    try {
      result = await ref.read(mediaRepositoryProvider).analyze(url);
    } catch (_) {
      if (mounted) _analyze();
      return;
    }
    if (!mounted) return;
    switch (result) {
      case AnalysisSuccess(:final media):
        if (media.formats.isEmpty) {
          _analyze();
          return;
        }
        final format = media.formats.firstWhere(
          (f) => !f.isAudioOnly,
          orElse: () => media.formats.first,
        );
        await ref.read(downloadRepositoryProvider).enqueue(media, format);
        if (!mounted) return;
        messenger.showSnackBar(SnackBar(content: Text(l10n.queuedForDownload)));
        widget.onOpenDownloads();
      case AnalysisLimitation():
      case AnalysisError():
        _analyze();
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.clipboardEmpty)));
      return;
    }
    setState(() => _urlController.text = text);
  }

  void _analyze() {
    final url = _urlController.text.trim();
    if (!UrlValidator.isValidHttpUrl(url)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.invalidUrl)));
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AnalysisScreen(url: url)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(downloadTasksProvider);
    final premium = ref.watch(settingsProvider).premiumVerified;
    final detected = _urlController.text.trim().isEmpty
        ? null
        : UrlValidator.detectPlatform(_urlController.text.trim());

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                const AppLogo(size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.appName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        l10n.tagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (premium)
                  const Chip(
                    avatar: Icon(Icons.workspace_premium_rounded, size: 18),
                    label: Text('Premium'),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('urlField'),
                      controller: _urlController,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => _analyze(),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: l10n.pasteUrlHint,
                        prefixIcon: const Icon(Icons.link_rounded),
                        suffixIcon: _urlController.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () =>
                                    setState(() => _urlController.clear()),
                              ),
                      ),
                    ),
                    if (detected != null &&
                        detected != PlatformType.unknown) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Chip(
                          avatar: Icon(platformIcon(detected), size: 18),
                          label: Text(detected.label),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _paste,
                            icon: const Icon(Icons.content_paste_rounded),
                            label: Text(l10n.paste),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            key: const Key('analyzeButton'),
                            onPressed: _analyze,
                            icon: const Icon(Icons.search_rounded),
                            label: Text(l10n.analyze),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SectionTitle(l10n.supportedPlatforms),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final platform in PlatformType.values)
                  if (platform != PlatformType.unknown)
                    Chip(
                      avatar: Icon(platformIcon(platform), size: 18),
                      label: Text(platform.label),
                    ),
              ],
            ),
            if (!premium) ...[
              const SizedBox(height: 24),
              _PremiumCard(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PremiumScreen()),
                ),
              ),
            ],
            SectionTitle(
              l10n.recentDownloads,
              trailing: TextButton(
                onPressed: widget.onOpenDownloads,
                child: Text(l10n.seeAll),
              ),
            ),
            tasksAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('$e'),
              data: (tasks) {
                if (tasks.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: EmptyState(
                        icon: Icons.download_rounded,
                        message: l10n.noDownloadsYet,
                        hint: l10n.noDownloadsHint,
                      ),
                    ),
                  );
                }
                final recent = [...tasks]
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                return Column(
                  children: [
                    for (final task in recent.take(5)) ...[
                      TaskTile(task: task, compact: true),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Text(
              l10n.rightsNotice,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PremiumCard extends StatelessWidget {
  const _PremiumCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: const Icon(
          Icons.workspace_premium_rounded,
          color: Colors.white,
          size: 36,
        ),
        title: Text(
          l10n.premiumTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        subtitle: Text(
          l10n.premiumSubtitle,
          style: const TextStyle(color: Colors.white70),
        ),
        trailing: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.purple,
            minimumSize: const Size(0, 40),
          ),
          onPressed: onTap,
          child: Text(l10n.upgrade),
        ),
        onTap: onTap,
      ),
    );
  }
}
