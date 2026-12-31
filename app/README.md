# Media Downloader Pro — Flutter app

Android app (Flutter, Material 3, dark-first) to analyze supported media links
and download content the user owns or has rights to. Arabic + English with
full RTL. Package / applicationId: `com.mediadownloader.pro`.

> Honest scope note: some platforms restrict direct downloads or protect
> content with DRM, login, or paywalls. This app does **not** bypass any of
> that. When the domain layer returns an `AnalysisLimitation`, the UI shows
> the limitation and the official way to save the content instead.

## Structure

```
app/
  pubspec.yaml
  android/                  applicationId com.mediadownloader.pro, minSdk 24,
                            target/compile SDK 35, adaptive vector icon, splash
  lib/
    main.dart               entry point (prefs, notifications init, ProviderScope)
    app.dart                MaterialApp: themes, locales (en/ar, RTL)
    l10n/app_localizations.dart   manual localization (no codegen step)
    presentation/
      providers.dart        Riverpod wiring + persisted settings
      theme/app_theme.dart  black/charcoal + electric blue/purple, light mode too
      widgets/              shared widgets, download task tile
      screens/              splash, onboarding, home, analysis, downloads
                            (active + history), library, premium, settings,
                            language, storage, privacy, terms, help, players
    domain/  data/  core/   owned by the download-engine agent (see contracts)
  test/widget_test.dart     UI widget tests with fake repositories
```

### Contracts the UI codes against

- `domain/entities/media_info.dart` — `MediaInfo`, `MediaFormat`
- `domain/entities/platform_type.dart` — `PlatformType` + `label` extension
- `domain/entities/download_task.dart` — `DownloadTask`, `DownloadStatus`
- `domain/repositories/media_repository.dart` — `MediaRepository.analyze`
  returning `AnalysisSuccess` / `AnalysisLimitation` / `AnalysisError`
- `domain/repositories/download_repository.dart` — `watchTasks()` stream +
  enqueue/pause/resume/cancel/retry/delete/toggleFavorite
- `data/repositories/media_repository_impl.dart` — `MediaRepositoryImpl()`
- `data/repositories/download_repository_impl.dart` —
  `DownloadRepositoryImpl()` + `init()`
- `core/utils/url_validator.dart` — `UrlValidator.isValidHttpUrl`,
  `UrlValidator.detectPlatform`

Repositories are wired in `presentation/providers.dart` and are overridable
in tests. If a contract payload field is named differently (e.g.
`AnalysisSuccess.media`), the only UI touch-point is the `switch` in
`presentation/screens/analysis_screen.dart`.

## Run / build

Requires Flutter stable (≥ 3.24, Dart ≥ 3.5) and the Android SDK.

```bash
cd app
flutter pub get
flutter run                      # debug on a connected device/emulator
flutter test                     # widget tests
flutter build apk --release      # APK (sideload/testing)
flutter build appbundle --release  # AAB for Google Play
```

If the Gradle wrapper jar is missing in a fresh checkout, regenerate the
Android scaffold bits without touching `lib/`:

```bash
flutter create --platforms=android --org com.mediadownloader --project-name media_downloader_pro .
# then re-check applicationId (must stay com.mediadownloader.pro) and the
# permissions in android/app/src/main/AndroidManifest.xml
```

Backend base URL for purchase verification is a build-time define:

```bash
flutter build appbundle --release --dart-define=BACKEND_BASE_URL=https://api.yourdomain.com
```

## Dependencies

UI: `flutter_riverpod`, `shared_preferences`, `share_plus`, `open_filex`,
`video_player`, `just_audio`, `in_app_purchase`, `connectivity_plus`
(Wi-Fi-only check), `path_provider`.

Added also for the download-engine agent (`lib/data`, `lib/core`): `dio`,
`permission_handler`, `flutter_local_notifications`, `workmanager`,
`path_provider`, `connectivity_plus`. The engine agent should declare its
foreground `<service android:foregroundServiceType="dataSync">` in the
manifest (permissions are already declared) and post progress notifications
using the plugin initialized in `main.dart`.

## Google Play Billing setup (Ahmed must do this)

Premium will show "plans not configured" until all of this is done:

1. Create a Google Play Console developer account and create the app with
   package name **`com.mediadownloader.pro`** (cannot be changed later).
2. Create a signing keystore and keep it safe:
   `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
   Wire it in `android/app/build.gradle.kts` (replace the debug signing
   TODO) via a `key.properties` file that is **not** committed.
3. In Play Console → Monetize → Products → Subscriptions, create:
   - `premium_monthly` — monthly subscription
   - `premium_annual` — annual subscription
   with prices and a base plan each. IDs must match the constants in
   `lib/presentation/screens/premium_screen.dart` exactly.
4. Upload an AAB to at least the **internal testing** track and add tester
   accounts; billing only works for builds installed from Play (or with a
   properly signed build + license testers).
5. Deploy the backend verification endpoint `POST /verify-purchase`
   accepting `{productId, purchaseToken, source}` and returning
   `{"verified": true}` only after validating the token with the Google
   Play Developer API (service account with Play Console permissions).
   The app never grants Premium from the client flag alone; until the
   server confirms, the UI shows "pending verification".
6. Complete Play Console requirements: privacy policy URL, data safety
   form, content rating, store listing. Note: downloader apps face extra
   Play policy scrutiny (IP / YouTube terms) — the limitation/official-
   guidance flow exists for that reason; do not market DRM or paywall
   bypassing.

## Notes / known limitations

- Library "rename" changes the display name (persisted locally), not the
  file on disk, so repository file paths stay valid for playback/share.
- Storage screen shows space used by downloads (from task metadata), not
  total device free space.
- Clipboard detection runs on app open/resume only (Android restriction),
  and never prompts twice for the same link.
- Prices on the Premium screen come from Google Play at runtime; there are
  no hard-coded prices.
