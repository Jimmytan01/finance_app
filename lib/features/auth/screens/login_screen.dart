// Satu screen untuk login dan register — pakai toggle tab di atas.
// Sengaja tidak dipisah jadi dua screen karena form-nya hampir identik,
// dan memisahkan justru bikin navigasi lebih ribet tanpa manfaat nyata.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_theme.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  // Controllers form — pakai satu set, field berbeda per tab
  final _emailCtrl    = TextEditingController();
  final _passCtrl     = TextEditingController();
  final _nameCtrl     = TextEditingController(); // hanya untuk register
  final _formKey      = GlobalKey<FormState>();

  bool _isLoading    = false;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  bool get _isRegisterTab => _tabCtrl.index == 1;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),

                  // ── Logo / header ────────────────────────
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.financeColors.cardBorder),
                    ),
                    child: Image.asset(
                      'assets/branding/splash_logo_sakurapi_512.png',
                      width: 44,
                      height: 44,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('SakuRapi',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          )),
                  const SizedBox(height: 6),
                  Text(
                    'Catat pengeluaranmu, kendalikan keuanganmu.',
                    style: TextStyle(
                        color: cs.onSurfaceVariant, fontSize: 14),
                  ),
                  const SizedBox(height: 32),

                  // ── Tab masuk / daftar ───────────────────
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TabBar(
                      controller: _tabCtrl,
                      indicator: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.financeColors.cardBorder),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      labelColor: cs.onSurface,
                      unselectedLabelColor: cs.onSurfaceVariant,
                      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
                      onTap: (_) => setState(() {}),
                      tabs: const [
                        Tab(text: 'Masuk'),
                        Tab(text: 'Daftar'),
                      ],
                    ),
                  ),
              const SizedBox(height: 24),

              // ── Form ─────────────────────────────────
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Nama (hanya register)
                    if (_isRegisterTab) ...[
                      _FormField(
                        controller:  _nameCtrl,
                        label:       'Nama lengkap',
                        icon:        Icons.person_outline,
                        validator:   (v) =>
                            v == null || v.trim().isEmpty
                                ? 'Nama tidak boleh kosong'
                                : null,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Email
                    _FormField(
                      controller:  _emailCtrl,
                      label:       'Email',
                      icon:        Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator:   (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Email tidak boleh kosong';
                        }
                        if (!v.contains('@')) {
                          return 'Format email tidak valid';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Password
                    TextFormField(
                      controller:    _passCtrl,
                      obscureText:   !_showPassword,
                      decoration:    InputDecoration(
                        labelText:   'Password',
                        prefixIcon:  const Icon(Icons.lock_outline, size: 20),
                        suffixIcon:  IconButton(
                          icon:      Icon(
                            _showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                          ),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                        border:        OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                                color: cs.outline.withValues(alpha: 0.6))),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Password tidak boleh kosong';
                        }
                        if (_isRegisterTab && v.length < 8) {
                          return 'Password minimal 8 karakter';
                        }
                        return null;
                      },
                    ),
                    if (!_isRegisterTab) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed:
                              _isLoading ? null : _showForgotPasswordSheet,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Lupa password?'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),

                    // Tombol submit
                    FilledButton(
                      onPressed:  _isLoading ? null : _submit,
                      style:      FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      child: _isLoading
                          ? const SizedBox(
                              width:  20,
                              height: 20,
                              child:  CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color:       Colors.white),
                            )
                          : Text(
                              _isRegisterTab ? 'Buat Akun' : 'Masuk',
                              style: const TextStyle(
                                  fontSize:   16,
                                  fontWeight: FontWeight.w600),
                            ),
                    ),
                  ],
                ),
              ),

              // ── Hint untuk dev/testing ───────────────
              const SizedBox(height: 32),
              Center(
                child: Text(
                  'Data tersimpan aman di Supabase\ndan tersinkronisasi ke semua device kamu',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);

    try {
      final auth  = ref.read(authServiceProvider);
      final email = _emailCtrl.text.trim();
      final pass  = _passCtrl.text;

      if (_isRegisterTab) {
        // Daftar akun baru
        await auth.signUpWithEmail(
            email, pass, _nameCtrl.text.trim());

        if (mounted) {
          // Beberapa Supabase project perlu email verification dulu.
          // Tampilkan info ini ke user.
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:  Text(
                'Akun dibuat! Cek email untuk verifikasi, lalu masuk.'),
            duration: Duration(seconds: 5),
          ));
          // Pindah ke tab login
          _tabCtrl.animateTo(0);
          setState(() {});
        }
      } else {
        // Login
        await auth.signInWithEmail(email, pass);

        // AuthGate akan otomatis routing ke HomeShell karena
        // authStateProvider emit event baru setelah login berhasil.
        // Kita tidak perlu Navigator.push di sini.

        // Register device dan trigger initial sync
        await auth.registerDevice();
      }
    } on AuthException catch (e) {
      if (mounted) _showError(friendlyAuthError(e.message));
    } catch (e, stackTrace) {
      AppLogger.error(
        'Authentication request failed unexpectedly',
        scope: 'auth',
        error: e,
        stackTrace: stackTrace,
      );
      if (mounted) _showError('Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:         Text(msg),
      backgroundColor: Theme.of(context).colorScheme.error,
      behavior:        SnackBarBehavior.floating,
    ));
  }

  Future<void> _showForgotPasswordSheet() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _ForgotPasswordSheet(
        initialEmail: _emailCtrl.text.trim(),
      ),
    );

    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _ForgotPasswordSheet extends ConsumerStatefulWidget {
  final String initialEmail;

  const _ForgotPasswordSheet({required this.initialEmail});

  @override
  ConsumerState<_ForgotPasswordSheet> createState() =>
      _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<_ForgotPasswordSheet> {
  final _emailFormKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  late final TextEditingController _emailCtrl;
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  bool _isLoading = false;
  bool _emailSent = false;
  bool _showOtpStep = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reset Password',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              _showOtpStep
                  ? 'Masukkan kode OTP dari email dan buat password baru.'
                  : 'Masukkan email akunmu untuk menerima link atau kode reset password.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
            ),
            const SizedBox(height: 16),
            if (_emailSent) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Instruksi reset password telah dikirim ke ${_emailCtrl.text.trim()}. Cek inbox atau folder spam.',
                  style: TextStyle(
                    color: cs.onPrimaryContainer,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_errorText != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorText!,
                  style: TextStyle(
                    color: cs.onErrorContainer,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (!_showOtpStep)
              Form(
                key: _emailFormKey,
                child: Column(
                  children: [
                    _FormField(
                      controller: _emailCtrl,
                      label: 'Email',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Email tidak boleh kosong';
                        }
                        if (!v.contains('@')) {
                          return 'Format email tidak valid';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _isLoading ? null : _sendResetEmail,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_emailSent ? 'Kirim Ulang Email' : 'Kirim Email Reset'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => setState(() {
                                _errorText = null;
                                _showOtpStep = true;
                              }),
                      child: const Text('Sudah punya kode OTP? Masukkan kode'),
                    ),
                  ],
                ),
              )
            else
              Form(
                key: _otpFormKey,
                child: Column(
                  children: [
                    _FormField(
                      controller: _emailCtrl,
                      label: 'Email',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Email tidak boleh kosong';
                        }
                        if (!v.contains('@')) {
                          return 'Format email tidak valid';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    _FormField(
                      controller: _otpCtrl,
                      label: 'Kode OTP',
                      icon: Icons.pin_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Kode OTP tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _newPassCtrl,
                      obscureText: !_showNewPassword,
                      decoration: InputDecoration(
                        labelText: 'Password baru',
                        prefixIcon: const Icon(Icons.lock_outline, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _showNewPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                          ),
                          onPressed: () => setState(
                            () => _showNewPassword = !_showNewPassword,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: cs.outline.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Password baru tidak boleh kosong';
                        }
                        if (v.length < 8) {
                          return 'Password minimal 8 karakter';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmPassCtrl,
                      obscureText: !_showConfirmPassword,
                      decoration: InputDecoration(
                        labelText: 'Konfirmasi password baru',
                        prefixIcon: const Icon(Icons.lock_outline, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _showConfirmPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                          ),
                          onPressed: () => setState(
                            () => _showConfirmPassword = !_showConfirmPassword,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: cs.outline.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Konfirmasi password tidak boleh kosong';
                        }
                        if (v != _newPassCtrl.text) {
                          return 'Konfirmasi password tidak cocok';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _isLoading ? null : _verifyOtpAndReset,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Simpan Password Baru'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => setState(() {
                                _errorText = null;
                                _showOtpStep = false;
                              }),
                      child: const Text('Kembali ke kirim email'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendResetEmail() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      final auth = ref.read(authServiceProvider);
      await auth.resetPasswordForEmail(_emailCtrl.text.trim());
      if (mounted) {
        setState(() {
          _emailSent = true;
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _errorText = friendlyAuthError(e.message));
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'Reset password email request failed unexpectedly',
        scope: 'auth',
        error: e,
        stackTrace: stackTrace,
      );
      if (mounted) {
        setState(() => _errorText = 'Terjadi kesalahan: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtpAndReset() async {
    if (!(_otpFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    final resettingNotifier = ref.read(isResettingPasswordProvider.notifier);
    resettingNotifier.state = true;

    try {
      final auth = ref.read(authServiceProvider);
      await auth.verifyRecoveryOtp(
        email: _emailCtrl.text.trim(),
        token: _otpCtrl.text.trim(),
      );
      await auth.updatePassword(_newPassCtrl.text);
      await auth.signOut();

      if (mounted) {
        Navigator.of(context).pop(
          'Password berhasil direset. Silakan masuk dengan password baru.',
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _errorText = friendlyAuthError(e.message));
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'OTP password reset failed unexpectedly',
        scope: 'auth',
        error: e,
        stackTrace: stackTrace,
      );
      if (mounted) {
        setState(() => _errorText = 'Terjadi kesalahan: $e');
      }
    } finally {
      resettingNotifier.state = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String                label;
  final IconData              icon;
  final TextInputType?        keyboardType;
  final String? Function(String?)? validator;
  final TextCapitalization    textCapitalization;

  const _FormField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.validator,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TextFormField(
      controller:         controller,
      keyboardType:       keyboardType,
      textCapitalization: textCapitalization,
      validator:          validator,
      decoration: InputDecoration(
        labelText:    label,
        prefixIcon:   Icon(icon, size: 20),
        border:        OutlineInputBorder(
            borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:   BorderSide(color: cs.outline.withOpacity(0.4))),
      ),
    );
  }
}
