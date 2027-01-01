import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/screens/about_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const versionChannel = MethodChannel('com.mediadownloader.pro/app');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(versionChannel, (call) async {
      if (call.method == 'version') {
        return <String, Object?>{'version': '1.0.0', 'build': '1'};
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(versionChannel, null);
  });

  Widget wrap(Widget child, {Locale locale = const Locale('en')}) {
    return MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    );
  }

  testWidgets('shows the app name, installed version, developer and contact',
      (tester) async {
    await tester.pumpWidget(wrap(const AboutScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Media Downloader Pro'), findsOneWidget);
    expect(find.text('App version: 1.0.0 (1)'), findsOneWidget);
    expect(find.text('Ahmed Said'), findsOneWidget);
    expect(find.text('mediadownloaderpro.app@gmail.com'), findsOneWidget);
  });

  testWidgets('renders in Arabic with the same facts', (tester) async {
    await tester.pumpWidget(
      wrap(const AboutScreen(), locale: const Locale('ar')),
    );
    await tester.pumpAndSettle();

    expect(find.text('حول التطبيق'), findsOneWidget);
    expect(find.text('Ahmed Said'), findsOneWidget);
    expect(find.text('mediadownloaderpro.app@gmail.com'), findsOneWidget);
    expect(find.text('إصدار التطبيق: 1.0.0 (1)'), findsOneWidget);
  });

  testWidgets('carries no other contact routes or links', (tester) async {
    await tester.pumpWidget(wrap(const AboutScreen()));
    await tester.pumpAndSettle();

    // Exactly two actionable rows: the developer (plain text) and the one
    // email address. Anything else would be a link he did not ask for.
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.byIcon(Icons.open_in_new_rounded), findsOneWidget);
  });
}
