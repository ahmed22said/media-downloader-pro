import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/data/download/download_engine.dart';
import 'package:media_downloader_pro/data/download/ytdlp_engine.dart';
import 'package:media_downloader_pro/data/repositories/download_repository_impl.dart';
import 'package:media_downloader_pro/data/repositories/media_repository_impl.dart';
import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/domain/repositories/download_repository.dart';
import 'package:media_downloader_pro/domain/repositories/media_repository.dart';

/// Overridden in main() with the real instance; overridable in tests.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

/// On-device download engine (yt-dlp + FFmpeg inside the app). Shared by the
/// media repository (resolving links) and the download engine (fetching).
final ytdlpEngineProvider = Provider<YtDlpEngine>((ref) => YtDlpEngine());

/// Repository wiring. Both are overridable in tests / previews.
final mediaRepositoryProvider = Provider<MediaRepository>(
  (ref) => MediaRepositoryImpl(engine: ref.watch(ytdlpEngineProvider)),
);

final downloadRepositoryProvider = Provider<DownloadRepository>((ref) {
  final impl = DownloadRepositoryImpl(
    engine: DownloadEngine(ytdlp: ref.watch(ytdlpEngineProvider)),
  );
  // Fire-and-forget init; the task stream emits once storage is loaded.
  unawaited(impl.init().catchError((Object _) {}));
  return impl;
});

final downloadTasksProvider = StreamProvider<List<DownloadTask>>(
  (ref) => ref.watch(downloadRepositoryProvider).watchTasks(),
);

// ---------------------------------------------------------------------------
// Settings (persisted)
// ---------------------------------------------------------------------------

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.locale,
    this.wifiOnly = false,
    this.autoShareDownload = true,
    this.onboardingSeen = false,
    this.premiumVerified = false,
  });

  final ThemeMode themeMode;

  /// null = follow system locale.
  final Locale? locale;
  final bool wifiOnly;

  /// Start the download immediately when a link is shared into the app,
  /// instead of opening the format picker.
  final bool autoShareDownload;
  final bool onboardingSeen;

  /// Only ever set to true after the backend verifies a Play purchase
  /// server-side (see premium_screen.dart). Never trust the client alone.
  final bool premiumVerified;

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    bool clearLocale = false,
    bool? wifiOnly,
    bool? autoShareDownload,
    bool? onboardingSeen,
    bool? premiumVerified,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      locale: clearLocale ? null : (locale ?? this.locale),
      wifiOnly: wifiOnly ?? this.wifiOnly,
      autoShareDownload: autoShareDownload ?? this.autoShareDownload,
      onboardingSeen: onboardingSeen ?? this.onboardingSeen,
      premiumVerified: premiumVerified ?? this.premiumVerified,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier(this._prefs) : super(_load(_prefs));

  final SharedPreferences _prefs;

  static const _kTheme = 'settings.themeMode';
  static const _kLocale = 'settings.locale';
  static const _kWifiOnly = 'settings.wifiOnly';
  static const _kAutoShare = 'settings.autoShareDownload';
  static const _kOnboarding = 'settings.onboardingSeen';
  static const _kPremium = 'settings.premiumVerified';

  static AppSettings _load(SharedPreferences p) {
    final themeName = p.getString(_kTheme);
    final localeCode = p.getString(_kLocale);
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => ThemeMode.dark, // dark by default
      ),
      locale: localeCode == null ? null : Locale(localeCode),
      wifiOnly: p.getBool(_kWifiOnly) ?? false,
      autoShareDownload: p.getBool(_kAutoShare) ?? true,
      onboardingSeen: p.getBool(_kOnboarding) ?? false,
      premiumVerified: p.getBool(_kPremium) ?? false,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs.setString(_kTheme, mode.name);
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale == null
        ? state.copyWith(clearLocale: true)
        : state.copyWith(locale: locale);
    if (locale == null) {
      await _prefs.remove(_kLocale);
    } else {
      await _prefs.setString(_kLocale, locale.languageCode);
    }
  }

  Future<void> setWifiOnly(bool value) async {
    state = state.copyWith(wifiOnly: value);
    await _prefs.setBool(_kWifiOnly, value);
  }

  Future<void> setAutoShareDownload(bool value) async {
    state = state.copyWith(autoShareDownload: value);
    await _prefs.setBool(_kAutoShare, value);
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(onboardingSeen: true);
    await _prefs.setBool(_kOnboarding, true);
  }

  /// Call ONLY after successful server-side purchase verification.
  Future<void> setPremiumVerified(bool value) async {
    state = state.copyWith(premiumVerified: value);
    await _prefs.setBool(_kPremium, value);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>(
  (ref) => SettingsNotifier(ref.watch(sharedPreferencesProvider)),
);

// ---------------------------------------------------------------------------
// Local display-name overrides (library "rename" without moving files,
// so repository file paths stay valid for playback/share).
// ---------------------------------------------------------------------------

class TitleOverridesNotifier extends StateNotifier<Map<String, String>> {
  TitleOverridesNotifier(this._prefs) : super(_load(_prefs));
  final SharedPreferences _prefs;
  static const _key = 'library.titleOverrides';

  static Map<String, String> _load(SharedPreferences p) {
    final raw = p.getString(_key);
    if (raw == null) return const {};
    try {
      return (jsonDecode(raw) as Map).cast<String, String>();
    } catch (_) {
      return const {};
    }
  }

  Future<void> rename(String taskId, String title) async {
    state = {...state, taskId: title};
    await _prefs.setString(_key, jsonEncode(state));
  }
}

final titleOverridesProvider =
    StateNotifierProvider<TitleOverridesNotifier, Map<String, String>>(
      (ref) => TitleOverridesNotifier(ref.watch(sharedPreferencesProvider)),
    );

String displayTitle(DownloadTask task, Map<String, String> overrides) =>
    overrides[task.id] ?? task.title;
