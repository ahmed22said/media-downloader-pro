import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/splash_onboarding.dart';
import 'package:media_downloader_pro/presentation/theme/app_theme.dart';

class MediaDownloaderProApp extends ConsumerWidget {
  const MediaDownloaderProApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Media Downloader Pro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode, // dark by default
      locale: settings.locale, // null = system; Arabic renders RTL
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(),
    );
  }
}
