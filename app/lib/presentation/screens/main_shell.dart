import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/core/utils/url_validator.dart';
import 'package:media_downloader_pro/domain/entities/platform_type.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/analysis_screen.dart';
import 'package:media_downloader_pro/presentation/screens/downloads_screen.dart';
import 'package:media_downloader_pro/presentation/screens/home_screen.dart';
import 'package:media_downloader_pro/presentation/screens/library_screen.dart';
import 'package:media_downloader_pro/features/files/presentation/file_manager_home_screen.dart';
import 'package:media_downloader_pro/features/scheduler/presentation/compose_post_screen.dart';
import 'package:media_downloader_pro/features/scheduler/presentation/scheduler_home_screen.dart';
import 'package:media_downloader_pro/presentation/screens/settings_screens.dart';

/// Bottom-navigation shell + clipboard link detection on open/resume.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _clipboardDialogShowing = false;

  static const _lastPromptedKey = 'clipboard.lastPromptedUrl';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkClipboard());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android only allows clipboard reads while the app is focused,
    // so check on resume (and once at startup above).
    if (state == AppLifecycleState.resumed) _checkClipboard();
  }

  Future<void> _checkClipboard() async {
    if (_clipboardDialogShowing || !mounted) return;
    final ClipboardData? data;
    try {
      data = await Clipboard.getData(Clipboard.kTextPlain);
    } catch (_) {
      return; // Clipboard unavailable — fail silently.
    }
    final url = data?.text?.trim() ?? '';
    if (!mounted || url.isEmpty) return;
    if (!UrlValidator.isValidHttpUrl(url)) return;
    if (UrlValidator.detectPlatform(url) == PlatformType.unknown) return;

    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getString(_lastPromptedKey) == url) return;

    _clipboardDialogShowing = true;
    final analyze = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.clipboardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.clipboardBody),
            const SizedBox(height: 10),
            Text(url,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.l10n.notNow),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.l10n.analyzeNow),
          ),
        ],
      ),
    );
    _clipboardDialogShowing = false;
    // Never prompt twice for the same link, whichever button was tapped.
    await prefs.setString(_lastPromptedKey, url);
    if (analyze == true && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AnalysisScreen(url: url)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onOpenDownloads: () => setState(() => _index = 1)),
          const DownloadsScreen(),
          const LibraryScreen(),
          FileManagerHomeScreen(
            onSendToScheduler: (path) => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ComposePostScreen(initialMediaPath: path),
              ),
            ),
          ),
          const SchedulerHomeScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_rounded),
            label: l10n.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.download_rounded),
            label: l10n.downloads,
          ),
          NavigationDestination(
            icon: const Icon(Icons.video_library_rounded),
            label: l10n.library,
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_rounded),
            label: Localizations.localeOf(context).languageCode == 'ar'
                ? 'الملفات'
                : 'Files',
          ),
          NavigationDestination(
            icon: const Icon(Icons.schedule_send_rounded),
            label: Localizations.localeOf(context).languageCode == 'ar'
                ? 'النشر'
                : 'Scheduler',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_rounded),
            label: l10n.settings,
          ),
        ],
      ),
    );
  }
}
