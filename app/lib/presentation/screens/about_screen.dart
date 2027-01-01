import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:media_downloader_pro/l10n/app_localizations.dart';

/// About the app: its name, the version actually installed, who made it, and
/// the one address to write to.
///
/// Deliberately small. No social accounts, no store links, no support portal:
/// a name and an email are what was asked for.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  /// Public contact address for the app.
  static const String contactEmail = 'mediadownloaderpro.app@gmail.com';
  static const String developerName = 'Ahmed Said';

  String? _version;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  /// Reads the installed version from the platform, so the screen cannot
  /// drift from what was actually built. Falls back to the localized string.
  Future<void> _loadVersion() async {
    String? label;
    try {
      final info = await PackageInfo.fromPlatform();
      final build = info.buildNumber;
      label = build.isEmpty ? info.version : '${info.version} ($build)';
    } catch (_) {
      label = null;
    }
    if (!mounted) return;
    setState(() => _version = label);
  }

  Future<void> _openContact() async {
    final uri = Uri(scheme: 'mailto', path: contactEmail);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (opened || !mounted) return;
    // No mail app on the device: leave the address on the clipboard so it is
    // still usable instead of doing nothing.
    await Clipboard.setData(const ClipboardData(text: contactEmail));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.contactCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final version = _version ?? l10n.version;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.about)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.download_rounded,
                      size: 34,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.appName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.appVersionLabel}: $version',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_rounded),
                  title: Text(l10n.developer),
                  subtitle: const Text(developerName),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.mail_rounded),
                  title: Text(l10n.contact),
                  subtitle: const Text(contactEmail),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: _openContact,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
