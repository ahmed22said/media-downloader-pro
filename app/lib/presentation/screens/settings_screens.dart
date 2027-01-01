import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/about_screen.dart';
import 'package:media_downloader_pro/presentation/screens/library_screen.dart';
import 'package:media_downloader_pro/presentation/screens/premium_screen.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    void push(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.workspace_premium_rounded),
                  title: Text(l10n.premium),
                  subtitle: Text(
                    settings.premiumVerified
                        ? l10n.premiumActive
                        : l10n.premiumSubtitle,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const PremiumScreen()),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.favorite_rounded),
                  title: Text(l10n.favorites),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      push(const LibraryScreen(initialFavoritesOnly: true)),
                ),
              ],
            ),
          ),
          SectionTitle(l10n.appearance),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: const Icon(Icons.dark_mode_rounded),
                    label: Text(l10n.dark),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: const Icon(Icons.light_mode_rounded),
                    label: Text(l10n.light),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: const Icon(Icons.brightness_auto_rounded),
                    label: Text(l10n.system),
                  ),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (s) => notifier.setThemeMode(s.first),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: Text(l10n.language),
                  subtitle: Text(
                    settings.locale == null
                        ? l10n.system
                        : settings.locale!.languageCode == 'ar'
                        ? l10n.arabic
                        : l10n.english,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const LanguageSettingsScreen()),
                ),
                const Divider(height: 1, indent: 56),
                SwitchListTile(
                  secondary: const Icon(Icons.wifi_rounded),
                  title: Text(l10n.wifiOnly),
                  subtitle: Text(l10n.wifiOnlyDesc),
                  value: settings.wifiOnly,
                  onChanged: notifier.setWifiOnly,
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.notifications_rounded),
                  title: Text(l10n.notifications),
                  subtitle: Text(l10n.notificationsDesc),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    final status = await Permission.notification.request();
                    if (!context.mounted) return;
                    if (status.isPermanentlyDenied) {
                      await openAppSettings();
                    } else {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(status.name)));
                    }
                  },
                ),
              ],
            ),
          ),
          SectionTitle(l10n.downloaderEngine),
          const _EngineCard(),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.folder_rounded),
                  title: Text(l10n.downloadFolder),
                  subtitle: const _DownloadFolderPath(),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.storage_rounded),
                  title: Text(l10n.storage),
                  subtitle: Text(l10n.storageDesc),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const StorageScreen()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_rounded),
                  title: Text(l10n.privacyPolicy),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const PrivacyPolicyScreen()),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.description_rounded),
                  title: Text(l10n.terms),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const TermsScreen()),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.help_rounded),
                  title: Text(l10n.help),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const HelpScreen()),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.info_rounded),
                  title: Text(l10n.about),
                  subtitle: Text('${l10n.appName} • ${l10n.version}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const AboutScreen()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadFolderPath extends StatelessWidget {
  const _DownloadFolderPath();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Directory>(
      // Matches the download engine: <app documents>/downloads.
      future: getApplicationDocumentsDirectory(),
      builder: (context, snapshot) {
        final path = snapshot.data?.path;
        return Text(
          path == null ? '…' : '$path/downloads',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

class LanguageSettingsScreen extends ConsumerWidget {
  const LanguageSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(settingsProvider).locale;
    final notifier = ref.read(settingsProvider.notifier);

    Widget tile(String label, Locale? locale) {
      final selected = current?.languageCode == locale?.languageCode;
      return ListTile(
        title: Text(label),
        trailing: selected ? const Icon(Icons.check_circle_rounded) : null,
        onTap: () => notifier.setLocale(locale),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.language)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Column(
              children: [
                tile(l10n.system, null),
                const Divider(height: 1),
                tile(l10n.english, const Locale('en')),
                const Divider(height: 1),
                tile(l10n.arabic, const Locale('ar')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StorageScreen extends ConsumerWidget {
  const StorageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tasksAsync = ref.watch(downloadTasksProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.storage)),
      body: tasksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            EmptyState(icon: Icons.error_outline_rounded, message: '$e'),
        data: (tasks) {
          final completed = tasks
              .where((t) => t.status == DownloadStatus.completed)
              .toList();
          int bytesOf(DownloadTask t) => t.totalBytes ?? t.downloadedBytes;
          final total = completed.fold<int>(0, (sum, t) => sum + bytesOf(t));
          final videos = completed
              .where((t) => isVideoFile(t.filePath))
              .fold<int>(0, (sum, t) => sum + bytesOf(t));
          final audio = completed
              .where((t) => isAudioFile(t.filePath))
              .fold<int>(0, (sum, t) => sum + bytesOf(t));
          final other = total - videos - audio;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.usedByDownloads,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        formatBytes(total),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text('${completed.length} ${l10n.filesCount}'),
                      if (total > 0) ...[
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Row(
                            children: [
                              if (videos > 0)
                                Expanded(
                                  flex: videos,
                                  child: Container(
                                    height: 10,
                                    color: Colors.blueAccent,
                                  ),
                                ),
                              if (audio > 0)
                                Expanded(
                                  flex: audio,
                                  child: Container(
                                    height: 10,
                                    color: Colors.purpleAccent,
                                  ),
                                ),
                              if (other > 0)
                                Expanded(
                                  flex: other,
                                  child: Container(
                                    height: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _LegendRow(Colors.blueAccent, l10n.videos, videos),
                        _LegendRow(Colors.purpleAccent, l10n.music, audio),
                        _LegendRow(Colors.grey, l10n.all, other),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.folder_rounded),
                  title: Text(l10n.downloadFolder),
                  subtitle: const _DownloadFolderPath(),
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                ),
                onPressed: completed.isEmpty
                    ? null
                    : () async {
                        final deleteFile = await confirmDelete(context);
                        if (deleteFile == null) return;
                        final repo = ref.read(downloadRepositoryProvider);
                        for (final task in completed) {
                          await repo.delete(task.id, deleteFile: deleteFile);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(l10n.deleted)));
                        }
                      },
                icon: const Icon(Icons.delete_sweep_rounded),
                label: Text(l10n.clearCompleted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow(this.color, this.label, this.bytes);
  final Color color;
  final String label;
  final int bytes;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          Text(formatBytes(bytes)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Legal / help (bilingual, honest, no placeholder lorem ipsum)
// ---------------------------------------------------------------------------

class _TextScreen extends StatelessWidget {
  const _TextScreen({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(body, style: const TextStyle(height: 1.65, fontSize: 15)),
      ),
    );
  }
}

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return _TextScreen(
      title: context.l10n.privacyPolicy,
      body: ar
          ? '''آخر تحديث: 2026

ما الذي يجمعه التطبيق؟
• الروابط التي تلصقها لتحليلها وتنزيلها، وتُستخدم فقط لجلب الوسائط التي طلبتها.
• سجل التنزيلات والإعدادات، ويُحفظ محليًا على جهازك.
• عند الشراء، رمز شراء Google Play، ويُرسل إلى خادمنا للتحقق من الاشتراك فقط.

ما الذي لا نفعله؟
• لا نبيع بياناتك الشخصية.
• لا نقرأ الحافظة إلا عند فتح التطبيق أو عودته للواجهة للتحقق من وجود رابط وسائط، ولا نرسل محتواها إلى أي خادم.
• لا نتجاوز حماية DRM أو تسجيل الدخول أو جدران الدفع في أي منصة.

الملفات المنزّلة تُحفظ على جهازك، وحذفها من المكتبة يحذفها من الجهاز إذا اخترت ذلك.

للاستفسار عن الخصوصية، تواصل معنا عبر صفحة التطبيق على Google Play.'''
          : '''Last updated: 2026

What the app collects
• Links you paste for analysis/download, used only to fetch the media you requested.
• Download history and settings, stored locally on your device.
• When you subscribe, your Google Play purchase token, sent to our server only to verify the subscription.

What we do not do
• We do not sell your personal data.
• The clipboard is checked only when the app opens or returns to the foreground, to detect a media link; its content is never sent to a server.
• We do not bypass DRM, login walls, or paywalls on any platform.

Downloaded files stay on your device; deleting them from the library removes them from the device if you choose that option.

For privacy questions, contact us through the app's Google Play listing.''',
    );
  }
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return _TextScreen(
      title: context.l10n.terms,
      body: ar
          ? '''باستخدامك Media Downloader Pro فأنت توافق على ما يلي:

1. نزّل فقط المحتوى الذي تملكه أو لديك إذن صريح بحفظه. أنت المسؤول عن احترام حقوق النشر وشروط كل منصة.
2. بعض المنصات تقيّد التنزيل المباشر أو تحمي المحتوى بـ DRM أو تسجيل الدخول أو الدفع؛ في هذه الحالات يعرض التطبيق الطريقة الرسمية للحفظ بدلًا من تجاوز الحماية.
3. اشتراك Premium يُدار عبر Google Play ويتجدد تلقائيًا ما لم يُلغَ من إعدادات اشتراكات Google Play قبل نهاية الفترة الحالية.
4. يُقدَّم التطبيق «كما هو» دون ضمانات؛ قد تتغير إتاحة المنصات والصيغ دون إشعار.
5. قد نحدّث هذه الشروط، وسيظهر التحديث داخل التطبيق.'''
          : '''By using Media Downloader Pro you agree to the following:

1. Only download content you own or have explicit permission to save. You are responsible for respecting copyright and each platform's terms.
2. Some platforms restrict direct downloads or protect content with DRM, login, or payment. In those cases the app shows the official way to save instead of bypassing protection.
3. Premium subscriptions are managed through Google Play and renew automatically unless canceled in Google Play subscription settings before the current period ends.
4. The app is provided "as is" without warranties; platform and format availability may change without notice.
5. We may update these terms; updates will appear in the app.''',
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    final items = ar
        ? const [
            (
              'فشل تحليل الرابط',
              'تأكد أن الرابط كامل ويبدأ بـ https، وأن المحتوى عام وليس خاصًا، ثم حاول مرة أخرى. بعض المنصات تقيّد التنزيل المباشر وسيعرض التطبيق الطريقة الرسمية للحفظ.',
            ),
            (
              'التنزيل بطيء أو توقف',
              'تحقق من الاتصال، وأوقف التنزيل مؤقتًا ثم استأنفه. إذا فعّلت «Wi-Fi فقط» فلن يبدأ التنزيل على بيانات الهاتف دون تأكيدك.',
            ),
            (
              'لا تصل إشعارات',
              'فعّل إذن الإشعارات من الإعدادات ← إشعارات التنزيل.',
            ),
            (
              'اشتريت Premium ولم يتفعّل',
              'يُفعَّل الاشتراك بعد تحقق خادمنا من الشراء مع Google Play. انتظر قليلًا ثم اضغط «استعادة المشتريات» في شاشة Premium، وتأكد أنك مسجل بنفس حساب Google.',
            ),
            (
              'أين تُحفظ الملفات؟',
              'في مجلد التنزيل الموضح في الإعدادات، ويمكنك تشغيلها ومشاركتها من المكتبة.',
            ),
          ]
        : const [
            (
              'Link analysis failed',
              'Make sure the link is complete, starts with https, and the content is public, then retry. Some platforms restrict direct downloads; the app will show the official way to save instead.',
            ),
            (
              'Download is slow or stuck',
              'Check your connection, then pause and resume. If "Wi-Fi only" is on, downloads on mobile data need your confirmation first.',
            ),
            (
              'No notifications',
              'Allow notification permission in Settings → Download notifications.',
            ),
            (
              'Bought Premium but it is not active',
              'Premium activates after our server verifies the purchase with Google Play. Wait a moment, then tap "Restore purchases" on the Premium screen and make sure you are signed in with the same Google account.',
            ),
            (
              'Where are files saved?',
              'In the download folder shown in Settings. You can play and share them from the Library.',
            ),
          ];
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.help)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ExpansionTile(
                    title: Text(
                      items[i].$1,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            items[i].$2,
                            style: const TextStyle(height: 1.55),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// On-device downloader: installed yt-dlp version, the update action, and
/// the share-to-download behaviour. yt-dlp ships with the app but its
/// extractors are updated constantly, so updating it here fixes a broken
/// platform without a new APK.
class _EngineCard extends ConsumerStatefulWidget {
  const _EngineCard();

  @override
  ConsumerState<_EngineCard> createState() => _EngineCardState();
}

class _EngineCardState extends ConsumerState<_EngineCard> {
  String? _version;
  bool _loadingVersion = true;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    String? version;
    try {
      version = await ref.read(ytdlpEngineProvider).version();
    } catch (_) {
      version = null;
    }
    if (!mounted) return;
    setState(() {
      _version = version;
      _loadingVersion = false;
    });
  }

  Future<void> _update() async {
    if (_updating) return;
    setState(() => _updating = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    String status;
    try {
      status = await ref.read(ytdlpEngineProvider).update();
    } catch (_) {
      status = 'ERROR';
    }
    await _loadVersion();
    if (!mounted) return;
    setState(() => _updating = false);
    final message = switch (status) {
      'DONE' => l10n.engineUpdated,
      'ALREADY_UP_TO_DATE' => l10n.engineUpToDate,
      _ => l10n.engineUpdateFailed,
    };
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.memory_rounded),
            title: Text(l10n.engineVersionLabel),
            subtitle: Text(
              _loadingVersion ? '…' : (_version ?? l10n.engineVersionUnknown),
            ),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.system_update_alt_rounded),
            title: Text(_updating ? l10n.engineUpdating : l10n.updateEngine),
            subtitle: Text(l10n.updateEngineDesc),
            trailing: _updating
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : const Icon(Icons.refresh_rounded),
            onTap: _updating ? null : _update,
          ),
          const Divider(height: 1, indent: 56),
          SwitchListTile(
            secondary: const Icon(Icons.share_rounded),
            title: Text(l10n.autoShareDownload),
            subtitle: Text(l10n.autoShareDownloadDesc),
            value: settings.autoShareDownload,
            onChanged: ref.read(settingsProvider.notifier).setAutoShareDownload,
          ),
        ],
      ),
    );
  }
}
