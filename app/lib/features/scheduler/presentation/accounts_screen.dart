import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/oauth_config.dart';
import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';
import 'scheduler_l10n.dart';
import 'scheduler_providers.dart';
import 'scheduler_widgets.dart';

/// Connected-accounts screen. Honest by construction: a platform is
/// "not connected" until a real official OAuth flow completes through
/// a backend token exchange (not implemented yet). Configuring a
/// client id only unlocks opening the official authorize page.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final data = ref.watch(schedulerDataProvider);
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(s.publishHonestNote)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final account in data.accounts) ...[
          _AccountCard(account: account),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.account});
  final SocialAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.sl10n;
    final platform = account.platform;
    final (statusText, statusColor) = switch (account.connectionStatus) {
      ConnectionStatus.notConnected => (s.notConnected, Colors.blueGrey),
      ConnectionStatus.oauthConfigured =>
        (s.oauthConfigured, Colors.orange),
      ConnectionStatus.connected => (s.connected, Colors.green),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(socialPlatformIcon(platform), size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(platform.displayName,
                          style: Theme.of(context).textTheme.titleMedium),
                      if (account.displayName.isNotEmpty)
                        Text(account.displayName,
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 12.5)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _editLabel(context, ref),
                    icon: const Icon(Icons.label_outline_rounded),
                    label: Text(s.isArabic ? 'تسمية' : 'Label'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _connect(context),
                    icon: const Icon(Icons.link_rounded),
                    label: Text(s.connect),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editLabel(BuildContext context, WidgetRef ref) async {
    final s = context.sl10n;
    final controller = TextEditingController(text: account.displayName);
    final label = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(account.platform.displayName),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: s.accountLabel),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(s.cancel)),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (label != null) {
      await ref
          .read(schedulerDataProvider.notifier)
          .setAccountLabel(account.platform, label);
    }
  }

  Future<void> _connect(BuildContext context) async {
    final s = context.sl10n;
    final platform = account.platform;
    final configured = OAuthConfig.isConfigured(platform);
    final authorizeUrl = OAuthConfig.authorizeUrl(
      platform,
      state: newSchedulerId(),
    );
    final body = platform == SocialPlatform.telegram
        ? s.telegramBody(platform.clientIdDefine)
        : configured
            ? s.oauthConfiguredBody(platform.displayName)
            : s.connectSetupBody(
                platform.displayName,
                platform.clientIdDefine,
                platform.developerPortal,
              );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${s.connect} ${platform.displayName}'),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(s.close),
          ),
          if (authorizeUrl != null)
            FilledButton.icon(
              onPressed: () async {
                // Official authorize page in the browser. The returned
                // code still needs the (not yet implemented) backend
                // token exchange — we do not pretend otherwise, and
                // we do not store the short-lived code.
                await launchUrl(authorizeUrl,
                    mode: LaunchMode.externalApplication);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              icon: const Icon(Icons.open_in_browser_rounded),
              label: Text(s.openBrowser),
            ),
        ],
      ),
    );
  }
}
