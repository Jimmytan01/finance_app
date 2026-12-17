// Entry point aplikasi. Setup logging, Riverpod + tema + routing.
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/env/env.dart';
import 'core/logging/app_logger.dart';
import 'core/auth/auth_providers.dart';
import 'core/providers/database_providers.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/reset_password_screen.dart';
import 'features/auth/screens/reset_password_link_error_screen.dart';
import 'features/bill/screens/bill_list_screen.dart';
import 'features/categories/providers/category_providers.dart';
import 'features/history/screens/history_screen.dart';
import 'features/report/screens/report_screen.dart';
import 'features/settings/screens/settings_screen.dart';
import 'features/transactions/providers/transaction_providers.dart';
import 'features/transactions/screens/transaction_list_screen.dart';
 
Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    _startApplication,
    (error, stackTrace) {
      AppLogger.error(
        'Uncaught asynchronous exception',
        scope: 'runtime',
        error: error,
        stackTrace: stackTrace,
      );
    },
  );
}

Future<void> _startApplication() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error(
      'Flutter framework exception',
      scope: 'runtime',
      error: details.exception,
      stackTrace: details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    AppLogger.error(
      'Unhandled platform exception',
      scope: 'runtime',
      error: error,
      stackTrace: stackTrace,
    );
    return false;
  };

  await AppLogger.initialize();
  AppLogger.info('Application starting', scope: 'lifecycle');

  // Supabase harus di-init sebelum runApp karena banyak provider
  // yang bergantung pada Supabase.instance.client
  try {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      anonKey: Env.supabaseAnonKey,
      // authOptions: mengaktifkan session persistence di device
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
  } catch (e, stackTrace) {
    AppLogger.error(
      'Supabase initialization failed',
      scope: 'auth',
      error: e,
      stackTrace: stackTrace,
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        // Override userId dari hardcode ke Supabase auth
        currentUserIdProvider.overrideWith((ref) {
          final user = ref.watch(currentUserProvider);
          // Kalau offline / belum login, pakai fallback supaya app
          // tetap bisa jalan dalam mode offline-only
          return user?.id ?? 'local-user-offline';
        }),

        // Override deviceId dari hardcode ke DB
        currentDeviceIdProvider.overrideWith((ref) {
          // deviceId dibaca async, tapi provider ini sync.
          // Kita return string kosong dulu, SyncNotifier yang
          // akan update setelah deviceId tersedia.
          // Solusi yang lebih proper: pakai FutureProvider untuk deviceId.
          return 'pending-device-id';
        }),

        // Override transactionService ke versi yang sync-aware
        transactionServiceProvider.overrideWith((ref) {
          return ref.watch(syncAwareTransactionServiceProvider);
        }),
        categoryServiceProvider.overrideWith((ref) {
          return ref.watch(syncAwareCategoryServiceProvider);
        }),
      ],
      child: const FinanceApp(),
    ),
  );
  AppLogger.info('Application started', scope: 'lifecycle');
}
 
class FinanceApp extends ConsumerWidget {
  const FinanceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'SakuRapi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const AuthGate(),
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => const AuthGate(),
      ),
    );
  }
}
 
// ─────────────────────────────────────────────────────────────
// AuthGate — routing otomatis berdasarkan status login.
// Semua navigasi login/logout terjadi di sini, bukan di screen.
// Kalau auth state berubah (login/logout), widget ini rebuild
// dan routing otomatis ke screen yang tepat.
// ─────────────────────────────────────────────────────────────
 
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});
 
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    final isResettingPassword = ref.watch(isResettingPasswordProvider);
    final isPasswordRecoveryFlow = ref.watch(isPasswordRecoveryFlowProvider);

    return authAsync.when(
      // Loading awal — cek apakah ada session yang tersimpan
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),

      // Auth callback failures are emitted as errors on Supabase's auth stream.
      // Make expired/mismatched recovery links actionable instead of silently
      // dropping the user at login or leaving the callback page blank.
      error: (_, __) => const ResetPasswordLinkErrorScreen(),

      data: (authState) {
        if (isResettingPassword) {
          return const LoginScreen();
        }

        if (isPasswordRecoveryFlow ||
            authState.event == AuthChangeEvent.passwordRecovery) {
          return const ResetPasswordScreen();
        }

        // Ada session aktif → masuk ke app
        if (authState.session != null) {
          // Pastikan SyncNotifier sudah aktif
          ref.watch(syncNotifierProvider);
          return const _HomeShell();
        }

        // Tidak ada session → tampilkan login
        return const LoginScreen();
      },
    );
  }
}
 
// ─────────────────────────────────────────────────────────────
// HomeShell — sama seperti Phase 4, tab keempat diganti Settings
// ─────────────────────────────────────────────────────────────
 
class _HomeShell extends StatefulWidget {
  const _HomeShell();
  @override
  State<_HomeShell> createState() => _HomeShellState();
}
 
class _HomeShellState extends State<_HomeShell> {
  int _idx = 0;
 
  static const _screens = [
    TransactionListScreen(),
    HistoryScreen(),
    ReportScreen(),
    BillListScreen(),
    SettingsScreen(),  // Phase 5: ganti placeholder profil
  ];
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _idx,
        children: _screens,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: context.colorScheme.outline, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _idx,
          onDestinationSelected: (i) => setState(() => _idx = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Laporan',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'Split Bill',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}


// ============================================================
//  STRUKTUR FOLDER LENGKAP SETELAH PHASE 2
// ============================================================
//
//  finance_app/
//  ├── lib/
//  │   ├── main.dart                              ← file ini
//  │   │
//  │   ├── core/
//  │   │   ├── database/
//  │   │   │   ├── app_database.dart              ← Phase 1 (+ patch dari dao_patch.dart)
//  │   │   │   └── app_database.g.dart            ← generated, jangan edit
//  │   │   │
//  │   │   └── providers/
//  │   │       └── database_providers.dart        ← Phase 2
//  │   │
//  │   └── features/
//  │       └── transactions/
//  │           ├── services/
//  │           │   └── transaction_service.dart   ← Phase 2
//  │           ├── providers/
//  │           │   └── transaction_providers.dart ← Phase 2
//  │           └── screens/
//  │               ├── transaction_list_screen.dart    ← Phase 2
//  │               ├── add_transaction_screen.dart     ← Phase 2
//  │               └── transaction_detail_screen.dart  ← Phase 2
//  │
//  ├── pubspec.yaml                               ← Phase 1
//  └── supabase/
//      └── migrations/
//          └── 001_initial.sql                    ← Phase 1 (supabase_migration.sql)
