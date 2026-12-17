import 'package:device_info_plus/device_info_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../database/app_database.dart';
 
const _uuid = Uuid();
 
class AuthService {
  final SupabaseClient _supabase;
  final AppDatabase   _db;
 
  AuthService({required SupabaseClient supabase, required AppDatabase db})
      : _supabase = supabase,
        _db       = db;
 
  // Shortcut — sering dipakai di berbagai tempat
  User? get currentUser => _supabase.auth.currentUser;
  bool  get isLoggedIn  => currentUser != null;
 
  // Stream auth state — dipakai di AuthGate untuk reactive routing.
  // Emit setiap kali user login, logout, atau token refresh.
  Stream<AuthState> get authStateStream =>
      _supabase.auth.onAuthStateChange;
 
  // ── Login ─────────────────────────────────────────────────
  Future<AuthResponse> signInWithEmail(String email, String password) =>
      _supabase.auth.signInWithPassword(
        email:    email,
        password: password,
      );
 
  Future<AuthResponse> signUpWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    final res = await _supabase.auth.signUp(
      email:    email,
      password: password,
      data:     {'name': displayName},
    );
    return res;
  }
 
  Future<void> signOut() async {
    await _supabase.auth.signOut();
    // Kita tidak hapus data lokal saat logout karena user mungkin
    // offline dan ingin tetap akses datanya. Data akan di-clear
    // hanya kalau user eksplisit memilih "Hapus data lokal" di settings.
  }

  static const String passwordResetRedirectUrl = 'sakurapi://reset-callback';

  /// Callback harus selalu kembali ke entry point aplikasi, bukan path layar
  /// yang kebetulan sedang dibuka. Path yang tidak dikenal oleh hosting web
  /// sering berakhir sebagai halaman kosong sebelum Flutter sempat berjalan.
  static String get webPasswordResetRedirectUrl {
    return buildWebPasswordResetRedirectUrl(Uri.base);
  }

  @visibleForTesting
  static String buildWebPasswordResetRedirectUrl(Uri currentUri) {
    return Uri(
      scheme: currentUri.scheme,
      host: currentUri.host,
      port: currentUri.hasPort ? currentUri.port : null,
      path: '/',
    ).toString();
  }

  // ── Reset Password ────────────────────────────────────────
  Future<void> resetPasswordForEmail(String email, {String? redirectTo}) =>
      _supabase.auth.resetPasswordForEmail(
        email,
        redirectTo: redirectTo ??
            (kIsWeb ? webPasswordResetRedirectUrl : passwordResetRedirectUrl),
      );

  Future<AuthResponse> verifyRecoveryOtp({
    required String email,
    required String token,
  }) =>
      _supabase.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.recovery,
      );

  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(UserAttributes(password: newPassword));
  }
 
  // ── Device registration ────────────────────────────────────
  // Dipanggil sekali setelah login berhasil. Kalau device ini sudah
  // pernah register sebelumnya (ada di DB lokal), skip saja.
  Future<String> registerDevice() async {
    final userId = currentUser?.id;
    if (userId == null) throw Exception('Harus login dulu');
 
    // Cek apakah device ini sudah pernah di-register
    final existing = await (_db.select(_db.devices)
          ..where((d) => d.userId.equals(userId)))
        .get();
 
    if (existing.isNotEmpty) {
      return existing.first.id;
    }
 
    // Ambil info device
    final info     = DeviceInfoPlugin();
    String deviceName, platform;
 
    if (kIsWeb) {
      deviceName = 'Browser';
      platform   = 'web';
    } else {
      try {
        if (defaultTargetPlatform == TargetPlatform.android) {
          final d  = await info.androidInfo;
          deviceName = '${d.manufacturer} ${d.model}';
          platform   = 'android';
        } else if (defaultTargetPlatform == TargetPlatform.iOS) {
          final d  = await info.iosInfo;
          deviceName = d.name;
          platform   = 'ios';
        } else if (defaultTargetPlatform == TargetPlatform.windows) {
          final d  = await info.windowsInfo;
          deviceName = d.computerName;
          platform   = 'windows';
        } else if (defaultTargetPlatform == TargetPlatform.macOS) {
          final d  = await info.macOsInfo;
          deviceName = d.computerName;
          platform   = 'macos';
        } else {
          final d  = await info.linuxInfo;
          deviceName = d.prettyName;
          platform   = 'linux';
        }
      } catch (_) {
        // Kalau gagal ambil info device, pakai fallback
        deviceName = 'Unknown Device';
        platform   = defaultTargetPlatform.name.toLowerCase();
      }
    }
 
    final deviceId = _uuid.v4();
    final now      = DateTime.now();
 
    // Simpan ke local DB
    await _db.into(_db.devices).insert(DevicesCompanion(
      id:         Value(deviceId),
      userId:     Value(userId),
      deviceName: Value(deviceName),
      platform:   Value(platform),
      createdAt:  Value(now),
    ));
 
    // Simpan juga ke Supabase supaya device terdaftar di semua device lain
    await _supabase.from('devices').upsert({
      'id':          deviceId,
      'user_id':     userId,
      'device_name': deviceName,
      'platform':    platform,
      'created_at':  now.toIso8601String(),
    });
 
    return deviceId;
  }
 
  // Ambil deviceId yang sudah tersimpan di local DB.
  // Return null kalau belum pernah register (seharusnya tidak terjadi setelah login).
  Future<String?> getLocalDeviceId() async {
    final userId = currentUser?.id;
    if (userId == null) return null;
 
    final row = await (_db.select(_db.devices)
          ..where((d) => d.userId.equals(userId))
          ..limit(1))
        .getSingleOrNull();
 
    return row?.id;
  }
}

/// Terjemahkan pesan error Supabase Auth menjadi pesan yang ramah pengguna.
String friendlyAuthError(String raw) {
  if (raw.contains('Invalid login credentials')) {
    return 'Email atau password salah';
  }
  if (raw.contains('Email not confirmed')) {
    return 'Verifikasi email dulu sebelum masuk';
  }
  if (raw.contains('User already registered')) {
    return 'Email ini sudah terdaftar, silakan masuk';
  }
  if (raw.contains('Password should be at least')) {
    return 'Password terlalu pendek (minimal 8 karakter)';
  }
  if (raw.contains('New password should be different')) {
    return 'Password baru tidak boleh sama dengan password lama';
  }
  if (raw.contains('Token has expired or is invalid') ||
      raw.contains('Invalid token')) {
    return 'Kode OTP tidak valid atau sudah kedaluwarsa';
  }
  if (raw.contains('Email rate limit exceeded') ||
      raw.contains('For security purposes')) {
    return 'Terlalu banyak permintaan, coba lagi beberapa saat lagi';
  }
  return raw;
}
