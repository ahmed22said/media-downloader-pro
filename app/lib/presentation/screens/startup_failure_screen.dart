import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shown instead of a dead app when startup cannot finish.
///
/// It exists so a launch failure is something he can read and send, rather
/// than a window that closes by itself.
class StartupFailureScreen extends StatelessWidget {
  const StartupFailureScreen({super.key, this.details, this.onContinue});

  final String? details;

  /// When set, a button offers to carry on with the normal app anyway.
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF2E7D32),
    );
    final text = (details == null || details!.trim().isEmpty)
        ? 'The app could not finish starting, and no error text was recorded.'
        : details!.trim();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(Icons.error_outline_rounded, size: 44),
              const SizedBox(height: 16),
              const Text(
                'Media Downloader Pro did not start',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'التطبيق لم يكمل التشغيل',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              const Text(
                'Send this text to whoever builds the app; it says what failed.',
              ),
              const SizedBox(height: 4),
              const Text('ابعت النص ده للمطوّر، هو بيقول إيه اللي وقف.'),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  text,
                  style: const TextStyle(fontSize: 12.5, height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Clipboard.setData(ClipboardData(text: text)),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy / نسخ'),
              ),
              if (onContinue != null) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: onContinue,
                  child: const Text('Continue anyway / المتابعة على أي حال'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
