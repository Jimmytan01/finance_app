// Halaman profil / settings — tab keempat di bottom nav.
// Berisi info akun, status sync, daftar device, dan tombol logout.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/providers/database_providers.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../features/categories/screens/manage_categories_screen.dart';
import '../../../features/transactions/providers/transaction_providers.dart';
import '../../../features/transactions/services/transaction_service.dart';
 
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
 
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user       = ref.watch(currentUserProvider);
    final syncStatus = ref.watch(syncStatusProvider);
 
    return Scaffold(
      appBar: AppBar(
        title:       const Text('Profil & Pengaturan'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ProfileCard(user: user),
          const SizedBox(height: 16),
 
          _SyncStatusCard(statusAsync: syncStatus),
          const SizedBox(height: 16),
 
          _SyncActions(),
          const SizedBox(height: 24),
 
          const _SettingsSection(
            title: 'Tampilan',
            tiles: [
              _ThemeSelectorTile(),
            ],
          ),
          const SizedBox(height: 16),

          _SettingsSection(
            title: 'Akun',
            tiles: [
              _SettingsTile(
                icon:     Icons.email_outlined,
                title:    'Email',
                subtitle: user?.email ?? '-',
              ),
            ],
          ),
          const SizedBox(height: 16),
 
          _SettingsSection(
            title: 'Data',
            tiles: [
              _SettingsTile(
                icon:     Icons.category_outlined,
                title:    'Kelola Kategori',
                subtitle: 'Tambah, ubah, atau hapus kategori transaksi',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ManageCategoriesScreen(),
                  ),
                ),
                color: Theme.of(context).colorScheme.primary,
              ),
              _SettingsTile(
                icon:     Icons.cloud_download_outlined,
                title:    'Pull ulang dari server',
                subtitle: 'Timpa data lokal dengan data dari server',
                onTap:    () => _confirmFullPull(context, ref),
                color:    Theme.of(context).colorScheme.tertiary,
              ),
              _SettingsTile(
                icon:     Icons.build_circle_outlined,
                title:    'Perbaiki data lokal',
                subtitle: 'Hitung ulang total semua transaksi',
                onTap:    () => _repairLocalData(context, ref),
                color:    Theme.of(context).colorScheme.secondary,
              ),
            ],
          ),
          const SizedBox(height: 24),

          const _SettingsSection(
            title: 'Dukungan',
            tiles: [_ExportLogsTile()],
          ),
          const SizedBox(height: 24),
 
          OutlinedButton.icon(
            onPressed: () => _confirmLogout(context, ref),
            icon:  const Icon(Icons.logout, size: 18),
            label: const Text('Keluar'),
            style: OutlinedButton.styleFrom(
              minimumSize:     const Size.fromHeight(48),
              foregroundColor: Theme.of(context).colorScheme.error,
              side: BorderSide(
                  color: Theme.of(context)
                      .colorScheme
                      .error
                      .withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
 
  // Perbaiki data lokal: recalculate semua total dari sum items
  Future<void> _repairLocalData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:   const Text('Perbaiki data lokal?'),
        content: const Text(
            'Ini akan menghitung ulang total semua transaksi '
            'berdasarkan item yang ada. Proses ini aman dan '
            'tidak menghapus data apapun.'),
        actions: [
          TextButton(
              onPressed:  () => Navigator.pop(ctx, false),
              child:      const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:     const Text('Perbaiki'),
          ),
        ],
      ),
    );
 
    if (confirmed != true || !context.mounted) return;
 
    // Tampilkan loading
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content:  Text('Memperbaiki data...'),
      duration: Duration(seconds: 30),
    ));
 
    try {
      final dao    = ref.read(transactionDaoProvider);
      final userId = ref.read(currentUserIdProvider);
 
      // Recalculate semua total
      await dao.recalculateAllTotals(userId);
 
      // Invalidate semua provider supaya UI refresh
      ref.invalidate(monthlyTransactionsProvider);
      ref.invalidate(monthlyCategorySummaryProvider);
      ref.invalidate(monthlyTotalProvider);
 
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:         Text('Data berhasil diperbaiki!'),
          backgroundColor: Colors.green,
          behavior:        SnackBarBehavior.floating,
        ));
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'Could not repair local transaction totals',
        scope: 'settings',
        error: e,
        stackTrace: stackTrace,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:         Text('Gagal: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ));
      }
    }
  }
 
  void _confirmFullPull(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title:   const Text('Pull ulang dari server?'),
        content: const Text(
            'Data lokal akan diganti dengan data dari server. '
            'Perubahan lokal yang belum tersync akan hilang. Lanjutkan?'),
        actions: [
          TextButton(
              onPressed:  () => Navigator.pop(ctx),
              child:      const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () async {
              Navigator.pop(ctx);
              final service =
                  ref.read(syncNotifierProvider).valueOrNull;
              if (service == null) return;
 
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content:  Text('Memuat ulang data dari server...'),
                    duration: Duration(seconds: 30),
                  ));
 
              final result = await service.initialPull();
 
              if (context.mounted) {
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(result.success
                      ? 'Data berhasil dimuat ulang (${result.pulledCount} record)'
                      : result.errorMessage ?? 'Gagal'),
                  backgroundColor: result.success
                      ? Colors.green
                      : Theme.of(context).colorScheme.error,
                ));
 
                // Kalau berhasil pull, langsung repair total juga
                if (result.success) {
                  final dao    = ref.read(transactionDaoProvider);
                  final userId = ref.read(currentUserIdProvider);
                  await dao.recalculateAllTotals(userId);
                  ref.invalidate(monthlyTransactionsProvider);
                  ref.invalidate(monthlyCategorySummaryProvider);
                  ref.invalidate(monthlyTotalProvider);
                }
              }
            },
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
  }
 
  void _confirmLogout(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title:   const Text('Keluar dari akun?'),
        content: const Text(
            'Kamu akan keluar dari akun ini. '
            'Data lokal tetap tersimpan di device.'),
        actions: [
          TextButton(
              onPressed:  () => Navigator.pop(ctx),
              child:      const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(authServiceProvider).signOut();
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}
 
// ─────────────────────────────────────────────────────────────
// Widgets (tidak berubah dari versi sebelumnya)
// ─────────────────────────────────────────────────────────────
 
class _ProfileCard extends StatelessWidget {
  final dynamic user;
  const _ProfileCard({required this.user});
 
  @override
  Widget build(BuildContext context) {
    final cs      = Theme.of(context).colorScheme;
    final name    = user?.userMetadata?['name'] as String? ?? 'Pengguna';
    final email   = user?.email ?? '-';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
 
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cs.primaryContainer, cs.secondaryContainer],
          begin:  Alignment.topLeft,
          end:    Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius:          30,
            backgroundColor: cs.primary,
            child: Text(initial,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize:   24,
                    color:      cs.onPrimary)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(email,
                    style: TextStyle(
                        fontSize: 13,
                        color:    cs.onSurface.withOpacity(0.6))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
 
class _SyncStatusCard extends StatelessWidget {
  final AsyncValue<SyncResult> statusAsync;
  const _SyncStatusCard({required this.statusAsync});
 
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return statusAsync.when(
      loading: () => _StatusBox(
          color:    cs.surfaceContainerHighest,
          icon:     Icons.sync,
          label:    'Menghubungkan...',
          sublabel: '',
          spinning: true),
      error: (_, __) => _StatusBox(
          color:     cs.errorContainer,
          icon:      Icons.sync_problem_outlined,
          label:     'Gagal terhubung',
          sublabel:  'Periksa koneksi internet',
          iconColor: cs.onErrorContainer),
      data: (result) {
        switch (result.status) {
          case SyncStatus.syncing:
            return _StatusBox(
                color:     cs.primaryContainer,
                icon:      Icons.sync,
                label:     'Menyinkronkan...',
                sublabel:  '',
                spinning:  true,
                iconColor: cs.onPrimaryContainer);
          case SyncStatus.success:
            return _StatusBox(
                color:     cs.tertiaryContainer,
                icon:      Icons.cloud_done_outlined,
                label:     'Tersinkronisasi',
                sublabel:  'Terakhir: ${TransactionService.formatDate(result.timestamp)}'
                    ' · ${result.pushedCount} push, ${result.pulledCount} pull',
                iconColor: cs.onTertiaryContainer);
          case SyncStatus.error:
            return _StatusBox(
                color:     cs.errorContainer,
                icon:      Icons.cloud_off_outlined,
                label:     'Sync gagal',
                sublabel:  result.errorMessage ?? 'Coba lagi nanti',
                iconColor: cs.onErrorContainer);
          case SyncStatus.idle:
            return _StatusBox(
                color:     cs.surfaceContainerHighest,
                icon:      Icons.cloud_outlined,
                label:     'Siap sync',
                sublabel:  'Offline — perubahan disimpan lokal',
                iconColor: cs.onSurface.withOpacity(0.5));
        }
      },
    );
  }
}
 
class _StatusBox extends StatelessWidget {
  final Color   color;
  final IconData icon;
  final String  label, sublabel;
  final Color?  iconColor;
  final bool    spinning;
  const _StatusBox({
    required this.color,
    required this.icon,
    required this.label,
    required this.sublabel,
    this.iconColor,
    this.spinning = false,
  });
 
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding:    const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        spinning
            ? SizedBox(
                width:  20,
                height: 20,
                child:  CircularProgressIndicator(
                    strokeWidth: 2,
                    color:       iconColor ?? cs.primary))
            : Icon(icon, size: 22, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14)),
            if (sublabel.isNotEmpty)
              Text(sublabel,
                  style: TextStyle(
                      fontSize: 11,
                      color:    cs.onSurface.withOpacity(0.5))),
          ]),
        ),
      ]),
    );
  }
}
 
class _SyncActions extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSyncing = ref.watch(syncStatusProvider).valueOrNull?.status ==
        SyncStatus.syncing;
    return OutlinedButton.icon(
      onPressed: isSyncing
          ? null
          : () => ref.read(syncNotifierProvider.notifier).sync(),
      icon: Icon(Icons.sync,
          size:  18,
          color: isSyncing
              ? Theme.of(context).colorScheme.onSurface.withOpacity(0.3)
              : null),
      label: Text(isSyncing ? 'Sedang sync...' : 'Sync sekarang'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        shape:       RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
 
class _SettingsSection extends StatelessWidget {
  final String       title;
  final List<Widget> tiles;
  const _SettingsSection({required this.title, required this.tiles});
 
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  )),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.financeColors.cardBorder),
          ),
          child: Column(children: tiles),
        ),
      ],
    );
  }
}
 
class _SettingsTile extends StatelessWidget {
  final IconData     icon;
  final String       title, subtitle;
  final VoidCallback? onTap;
  final Color?       color;
  final bool         isLoading;
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.color,
    this.isLoading = false,
  });
 
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon,
          size: 20,
          color: color ?? cs.onSurfaceVariant),
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle,
          style: TextStyle(
              fontSize: 12, color: cs.onSurfaceVariant)),
      trailing: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : onTap != null
              ? Icon(Icons.chevron_right,
                  size: 16, color: cs.onSurfaceVariant)
              : null,
      onTap: isLoading ? null : onTap,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
    );
  }
}

class _ThemeSelectorTile extends ConsumerWidget {
  const _ThemeSelectorTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.palette_outlined, size: 20, color: cs.primary),
              const SizedBox(width: 12),
              const Text(
                'Tema Aplikasi',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('Sistem'),
                  icon: Icon(Icons.brightness_auto_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Terang'),
                  icon: Icon(Icons.light_mode_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Gelap'),
                  icon: Icon(Icons.dark_mode_outlined, size: 16),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selected) {
                ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(selected.first);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportLogsTile extends StatefulWidget {
  const _ExportLogsTile();

  @override
  State<_ExportLogsTile> createState() => _ExportLogsTileState();
}

class _ExportLogsTileState extends State<_ExportLogsTile> {
  bool _isExporting = false;

  Future<void> _exportLogs() async {
    if (_isExporting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bagikan log aplikasi?'),
        content: const Text(
          'File berisi waktu dan detail teknis error. Periksa tujuan berbagi '
          'dan kirim hanya kepada orang yang membantu menangani masalah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isExporting = true);
    try {
      AppLogger.info('User requested a log export', scope: 'logging');
      final exportFile = await AppLogger.createExportFile();
      if (!mounted) return;
      final renderObject = context.findRenderObject();
      final renderBox = renderObject is RenderBox ? renderObject : null;
      final sharePositionOrigin = renderBox == null
          ? null
          : renderBox.localToGlobal(Offset.zero) & renderBox.size;
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(exportFile.path)],
          title: 'Log Finansialku',
          subject: 'Log aplikasi Finansialku',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );

      if (!mounted) return;
      final message = switch (result.status) {
        ShareResultStatus.success => 'Log berhasil dibagikan.',
        ShareResultStatus.dismissed => 'Berbagi log dibatalkan.',
        ShareResultStatus.unavailable =>
          'Menu berbagi ditutup. Jika log belum terkirim, coba lagi.',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (error, stackTrace) {
      AppLogger.error(
        'Could not export application logs',
        scope: 'logging',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Log gagal disiapkan. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsTile(
      icon: Icons.bug_report_outlined,
      title: _isExporting ? 'Menyiapkan log...' : 'Ekspor log aplikasi',
      subtitle: 'Bagikan file log untuk membantu melacak masalah',
      onTap: _exportLogs,
      isLoading: _isExporting,
    );
  }
}
