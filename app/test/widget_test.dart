import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/app.dart';
import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/domain/entities/media_info.dart';
import 'package:media_downloader_pro/domain/repositories/download_repository.dart';
import 'package:media_downloader_pro/domain/repositories/media_repository.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/premium_screen.dart';

class FakeMediaRepository implements MediaRepository {
  @override
  Future<AnalysisResult> analyze(String url) async =>
      AnalysisError('fake error');
}

class FakeDownloadRepository implements DownloadRepository {
  @override
  Stream<List<DownloadTask>> watchTasks() => Stream.value(const []);

  @override
  Future<void> enqueue(
    MediaInfo info,
    MediaFormat format, {
    bool allowMetered = false,
  }) async {}

  @override
  Future<void> pause(String id) async {}

  @override
  Future<void> resume(String id) async {}

  @override
  Future<void> cancel(String id) async {}

  @override
  Future<void> retry(String id) async {}

  @override
  Future<void> delete(String id, {bool deleteFile = false}) async {}

  @override
  Future<void> toggleFavorite(String id) async {}
}

Future<Widget> buildApp(Map<String, Object> prefsValues) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      mediaRepositoryProvider.overrideWithValue(FakeMediaRepository()),
      downloadRepositoryProvider.overrideWithValue(FakeDownloadRepository()),
    ],
    child: const MediaDownloaderProApp(),
  );
}

void main() {
  testWidgets('app pumps, splash leads to home with URL field',
      (tester) async {
    await tester.pumpWidget(await buildApp({
      'settings.onboardingSeen': true,
      'settings.locale': 'en',
    }));
    await tester.pump();
    expect(find.text('Media Downloader Pro'), findsWidgets);

    // Splash timer -> main shell / home.
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const Key('urlField')), findsOneWidget);
    expect(find.byKey(const Key('analyzeButton')), findsOneWidget);
    expect(find.text('Analyze'), findsOneWidget);
    expect(find.text('Supported platforms'), findsOneWidget);
  });

  testWidgets('first run shows onboarding', (tester) async {
    await tester.pumpWidget(await buildApp({
      'settings.locale': 'en',
    }));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(find.text('Paste any supported link'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('Arabic locale renders RTL', (tester) async {
    await tester.pumpWidget(await buildApp({
      'settings.onboardingSeen': true,
      'settings.locale': 'ar',
    }));
    await tester.pump(const Duration(milliseconds: 1200));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.byKey(const Key('analyzeButton')), findsOneWidget);
    expect(find.text('تحليل'), findsWidgets); // Analyze
    expect(find.text('الرئيسية'), findsOneWidget); // Home tab
    final context = tester.element(find.byKey(const Key('urlField')));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('premium screen shows comparison and plans section',
      (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          mediaRepositoryProvider.overrideWithValue(FakeMediaRepository()),
          downloadRepositoryProvider
              .overrideWithValue(FakeDownloadRepository()),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: PremiumScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Go Premium'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Choose your plan'), 200);
    expect(find.text('Choose your plan'), findsOneWidget);
    expect(find.text('Restore purchases'), findsOneWidget);
    // In tests there is no Play Store, so the honest unavailable/loading
    // state is shown instead of fake prices.
    await tester.pump(const Duration(seconds: 1));
  });
}
