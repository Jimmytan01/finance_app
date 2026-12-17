import 'package:flutter/material.dart';

import 'login_screen.dart';

/// Visible fallback for recovery callback failures, such as an expired link or
/// a PKCE verifier that is unavailable in this browser/device.
class ResetPasswordLinkErrorScreen extends StatelessWidget {
  const ResetPasswordLinkErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.link_off_rounded,
                    size: 56,
                    color: colors.error,
                    semanticLabel: 'Tautan reset tidak dapat digunakan',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Link reset tidak bisa diproses',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Link mungkin sudah kedaluwarsa atau dibuka di perangkat '
                    'yang berbeda. Kembali ke login, minta link baru, lalu '
                    'buka link tersebut di perangkat yang sama.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const LoginScreen(),
                        ),
                        (_) => false,
                      );
                    },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Kembali ke Login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
