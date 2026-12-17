import 'package:finance_app/core/auth/auth_providers.dart';
import 'package:finance_app/core/auth/auth_service.dart';
import 'package:finance_app/core/theme/app_theme.dart';
import 'package:finance_app/features/auth/screens/login_screen.dart';
import 'package:finance_app/features/auth/screens/reset_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeAuthService implements AuthService {
  String? resetEmailSentTo;
  String? verifiedEmail;
  String? verifiedToken;
  String? updatedPassword;
  int signOutCalls = 0;
  AuthException? errorToThrow;

  @override
  Future<void> resetPasswordForEmail(String email, {String? redirectTo}) async {
    if (errorToThrow != null) throw errorToThrow!;
    resetEmailSentTo = email;
  }

  @override
  Future<AuthResponse> verifyRecoveryOtp({
    required String email,
    required String token,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    verifiedEmail = email;
    verifiedToken = token;
    return AuthResponse();
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    if (errorToThrow != null) throw errorToThrow!;
    updatedPassword = newPassword;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapWithProviders(Widget child, AuthService authService) {
  return ProviderScope(
    overrides: [
      authServiceProvider.overrideWithValue(authService),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: child,
    ),
  );
}

void main() {
  testWidgets('Lupa password? hanya tampil di tab Masuk', (tester) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_wrapWithProviders(const LoginScreen(), auth));
    await tester.pumpAndSettle();

    expect(find.text('Lupa password?'), findsOneWidget);

    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Lupa password?'), findsNothing);
  });

  testWidgets('Mengirim email reset password dari LoginScreen', (tester) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_wrapWithProviders(const LoginScreen(), auth));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'user@example.com',
    );
    await tester.tap(find.text('Lupa password?'));
    await tester.pumpAndSettle();

    expect(find.text('Reset Password'), findsOneWidget);
    expect(find.text('user@example.com'), findsWidgets);

    await tester.tap(find.text('Kirim Email Reset'));
    await tester.pumpAndSettle();

    expect(auth.resetEmailSentTo, 'user@example.com');
    expect(
      find.textContaining('Instruksi reset password telah dikirim ke user@example.com'),
      findsOneWidget,
    );
    expect(find.text('Kirim Ulang Email'), findsOneWidget);
  });

  testWidgets('Reset password via OTP memvalidasi dan menyimpan password baru',
      (tester) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_wrapWithProviders(const LoginScreen(), auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lupa password?'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sudah punya kode OTP? Masukkan kode'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email').last,
      'user@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kode OTP'),
      '123456',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password baru'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Konfirmasi password baru'),
      'password123',
    );

    await tester.tap(find.text('Simpan Password Baru'));
    await tester.pumpAndSettle();

    expect(auth.verifiedEmail, 'user@example.com');
    expect(auth.verifiedToken, '123456');
    expect(auth.updatedPassword, 'password123');
    expect(auth.signOutCalls, 1);
    expect(
      find.text('Password berhasil direset. Silakan masuk dengan password baru.'),
      findsOneWidget,
    );
  });

  testWidgets('ResetPasswordScreen memvalidasi konfirmasi password',
      (tester) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(
      _wrapWithProviders(const ResetPasswordScreen(), auth),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password baru'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Konfirmasi password baru'),
      'berbeda123',
    );
    await tester.tap(find.text('Simpan Password Baru'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi password tidak cocok'), findsOneWidget);
    expect(auth.updatedPassword, isNull);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Konfirmasi password baru'),
      'password123',
    );
    await tester.tap(find.text('Simpan Password Baru'));
    await tester.pumpAndSettle();

    expect(auth.updatedPassword, 'password123');
    expect(auth.signOutCalls, 1);
  });
}
