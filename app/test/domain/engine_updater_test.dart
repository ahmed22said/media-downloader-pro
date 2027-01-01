import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../lib/data/download/engine_updater.dart';
import '../../lib/data/download/ytdlp_engine.dart';

/// Stands in for the platform channel so the update policy can be tested.
class FakeEngine extends YtDlpEngine {
  FakeEngine({this.versionValue = '2025.11.12', this.updateStatus = 'DONE'});

  String? versionValue;
  String updateStatus;
  bool throwOnUpdate = false;
  int updateCalls = 0;
  int versionCalls = 0;

  @override
  Future<String?> version() async {
    versionCalls++;
    return versionValue;
  }

  @override
  Future<String> update() async {
    updateCalls++;
    if (throwOnUpdate) throw const YtDlpException('no network');
    if (updateStatus == 'DONE') versionValue = '2026.12.12';
    return updateStatus;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('refreshes the engine on the first check and reports the new version',
      () async {
    final engine = FakeEngine();
    final result = await EngineUpdater(engine: engine).ensureFresh();

    expect(result.status, 'DONE');
    expect(result.failed, isFalse);
    expect(result.version, '2026.12.12');
    expect(result.label, 'yt-dlp 2026.12.12');
    expect(engine.updateCalls, 1);
  });

  test('does not check again inside the freshness window', () async {
    final engine = FakeEngine();
    await EngineUpdater(engine: engine).ensureFresh();
    expect(engine.updateCalls, 1);

    // A new instance (e.g. next app start) must read the stored state.
    final again = await EngineUpdater(engine: engine).ensureFresh();
    expect(again.fromCache, isTrue);
    expect(again.status, 'SKIPPED');
    expect(again.version, '2026.12.12');
    expect(engine.updateCalls, 1);
  });

  test('a failed update is reported, never thrown', () async {
    final engine = FakeEngine()..throwOnUpdate = true;
    final result = await EngineUpdater(engine: engine).ensureFresh();

    expect(result.status, 'ERROR');
    expect(result.failed, isTrue);
    expect(engine.updateCalls, 1);
  });

  test('a failure is retried on the short window, not the long one', () async {
    final engine = FakeEngine()..throwOnUpdate = true;
    final updater = EngineUpdater(
      engine: engine,
      retryAfterFailure: Duration.zero,
    );
    await updater.ensureFresh();
    engine.throwOnUpdate = false;
    final second = await updater.ensureFresh();

    expect(second.status, 'DONE');
    expect(engine.updateCalls, 2);
  });

  test('concurrent callers share one update', () async {
    final engine = FakeEngine();
    final updater = EngineUpdater(engine: engine);

    final results = await Future.wait([
      updater.ensureFresh(),
      updater.ensureFresh(),
      updater.ensureFresh(),
    ]);

    expect(engine.updateCalls, 1);
    expect(results.map((r) => r.status).toSet(), {'DONE'});
  });
}
