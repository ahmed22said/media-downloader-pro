import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:media_downloader_pro/domain/entities/media_info.dart';
import 'package:media_downloader_pro/domain/entities/platform_type.dart';
import 'package:media_downloader_pro/domain/repositories/media_repository.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/theme/app_theme.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';

class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key, required this.url});
  final String url;

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  late Future<AnalysisResult> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(mediaRepositoryProvider).analyze(widget.url);
  }

  void _retry() {
    setState(() {
      _future = ref.read(mediaRepositoryProvider).analyze(widget.url);
    });
  }

  /// Returns whether to go ahead, and whether the user explicitly chose to
  /// download on mobile data (which lifts the engine's Wi-Fi-only gate).
  Future<({bool proceed, bool allowMetered})> _confirmWifiIfNeeded() async {
    if (!ref.read(settingsProvider).wifiOnly) {
      return (proceed: true, allowMetered: false);
    }
    final results = await Connectivity().checkConnectivity();
    final onWifi =
        results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
    if (onWifi) return (proceed: true, allowMetered: false);
    if (!mounted) return (proceed: false, allowMetered: false);
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.wifiBlockedTitle),
        content: Text(context.l10n.wifiBlockedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.l10n.downloadAnyway),
          ),
        ],
      ),
    );
    final allowed = proceed ?? false;
    return (proceed: allowed, allowMetered: allowed);
  }

  Future<void> _download(MediaInfo info, MediaFormat format) async {
    final decision = await _confirmWifiIfNeeded();
    if (!decision.proceed) return;
    // Ask once; downloads still work if the user declines notifications.
    await Permission.notification.request();
    await ref
        .read(downloadRepositoryProvider)
        .enqueue(info, format, allowMetered: decision.allowMetered);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.queuedForDownload)));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.analyze)),
      body: FutureBuilder<AnalysisResult>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 18),
                  Text(l10n.analyzing),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36),
                    child: Text(
                      widget.url,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          if (snapshot.hasError) {
            return _ErrorView(message: '${snapshot.error}', onRetry: _retry);
          }
          final result = snapshot.data!;
          return switch (result) {
            AnalysisSuccess(:final media) => _SuccessView(
              info: media,
              onDownload: (format) => _download(media, format),
            ),
            AnalysisLimitation(
              :final platform,
              :final message,
              :final officialGuidance,
            ) =>
              _LimitationView(
                platform: platform,
                message: message,
                guidance: officialGuidance,
              ),
            AnalysisError(:final message) => _ErrorView(
              message: message,
              onRetry: _retry,
            ),
          };
        },
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmptyState(
            icon: Icons.error_outline_rounded,
            message: context.l10n.analysisFailed,
            hint: message,
          ),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.l10n.retry),
          ),
        ],
      ),
    );
  }
}

class _LimitationView extends StatelessWidget {
  const _LimitationView({
    required this.platform,
    required this.message,
    required this.guidance,
  });
  final PlatformType platform;
  final String message;
  final String guidance;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(platformIcon(platform), size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${platform.label} — ${l10n.limitationTitle}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(message, style: const TextStyle(height: 1.5)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: AppColors.electricBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.officialGuidance,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(guidance, style: const TextStyle(height: 1.55)),
              ],
            ),
          ),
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
    );
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.info, required this.onDownload});
  final MediaInfo info;
  final void Function(MediaFormat format) onDownload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final videoFormats = info.formats.where((f) => !f.isAudioOnly).toList()
      ..sort((a, b) => (b.height ?? 0).compareTo(a.height ?? 0));
    final audioFormats = info.formats.where((f) => f.isAudioOnly).toList()
      ..sort((a, b) => (b.bitrateKbps ?? 0).compareTo(a.bitrateKbps ?? 0));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: info.thumbnailUrl == null
                ? Container(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: const Icon(Icons.movie_rounded, size: 64),
                  )
                : Image.network(
                    info.thumbnailUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      child: const Icon(Icons.broken_image_rounded, size: 56),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Text(info.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            Chip(
              avatar: Icon(platformIcon(info.platform), size: 18),
              label: Text(info.displaySource),
            ),
            if (info.duration != null)
              Chip(
                avatar: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(formatDuration(info.duration)),
              ),
          ],
        ),
        if (videoFormats.isNotEmpty) ...[
          SectionTitle(l10n.videoFormats),
          for (final format in videoFormats) ...[
            _FormatTile(format: format, onDownload: () => onDownload(format)),
            const SizedBox(height: 10),
          ],
        ],
        if (audioFormats.isNotEmpty) ...[
          SectionTitle(l10n.audioOnly),
          for (final format in audioFormats) ...[
            _FormatTile(format: format, onDownload: () => onDownload(format)),
            const SizedBox(height: 10),
          ],
        ],
        if (info.formats.isEmpty)
          EmptyState(icon: Icons.search_off_rounded, message: l10n.noResults),
      ],
    );
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({required this.format, required this.onDownload});
  final MediaFormat format;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final details = [
      format.container.toUpperCase(),
      if (format.width != null && format.height != null)
        '${format.width}×${format.height}',
      if (format.bitrateKbps != null) '${format.bitrateKbps} kbps',
      format.sizeBytes == null
          ? context.l10n.unknownSize
          : formatBytes(format.sizeBytes),
    ].join(' • ');
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Icon(
          format.isAudioOnly
              ? Icons.audiotrack_rounded
              : Icons.high_quality_rounded,
        ),
        title: Text(
          format.label,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(details),
        trailing: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
          onPressed: onDownload,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(context.l10n.download),
        ),
      ),
    );
  }
}
