import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

enum SessionRoute { welcome, clientDashboard, adminDashboard }

class SessionCheckResult {
  final SessionRoute route;
  final bool expired;

  const SessionCheckResult({required this.route, this.expired = false});
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _keyRememberMe = 'parkspot_remember_me_7d';
  static const String _keyLastActiveMs = 'parkspot_last_active_ms';
  static const String _keyUserRole = 'parkspot_user_role';

  static const Duration _clientRememberDuration = Duration(days: 7);
  static const Duration _defaultSessionDuration = Duration(hours: 24);

  // Mengambil pengguna yang sedang login.
  User? get currentUser => _auth.currentUser;

  // Mendaftar akun manual menggunakan email dan password.
  Future<UserCredential> register({
    required String email,
    required String password,
  }) async {
    if (kIsWeb) {
      try {
        await _auth.setPersistence(Persistence.LOCAL);
      } catch (_) {}
    }

    return await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Masuk / memilih akun Gmail yang sudah login di perangkat atau browser pengguna.
  Future<UserCredential> signInWithGoogle({bool rememberMe = true}) async {
    if (kIsWeb) {
      try {
        await _auth.setPersistence(
          rememberMe ? Persistence.LOCAL : Persistence.SESSION,
        );
      } catch (_) {}
    }

    final googleProvider = GoogleAuthProvider()
      ..addScope('email')
      ..addScope('profile')
      ..setCustomParameters({'prompt': 'select_account'});

    if (kIsWeb) {
      return await _auth.signInWithPopup(googleProvider);
    } else {
      return await _auth.signInWithProvider(googleProvider);
    }
  }

  // Menyimpan metadata sesi lokal setelah profil Firestore & STNK dipastikan lengkap.
  Future<void> completeClientSession({
    required String uid,
    bool rememberMe = true,
  }) async {
    await _saveSessionMetadata(
      uid: uid,
      rememberMe: rememberMe,
      role: 'client',
    );
  }

  // Login manual menggunakan email dan password.
  Future<UserCredential> login({
    required String email,
    required String password,
    bool rememberMe = false,
    bool isAdmin = false,
  }) async {
    if (kIsWeb) {
      try {
        await _auth.setPersistence(
          rememberMe ? Persistence.LOCAL : Persistence.SESSION,
        );
      } catch (_) {}
    }

    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await _saveSessionMetadata(
      uid: credential.user?.uid,
      rememberMe: isAdmin ? false : rememberMe,
      role: isAdmin ? 'admin' : 'client',
    );

    return credential;
  }

  // Mengirim tautan reset password ke email pengguna.
  Future<void> sendPasswordResetEmail({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  // Mengirim ulang tautan verifikasi email ke Gmail pengguna.
  Future<void> sendVerificationEmailToCurrentUser() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Menyimpan preferensi sesi & stempel waktu aktivitas terakhir.
  Future<void> _saveSessionMetadata({
    required String? uid,
    required bool rememberMe,
    required String role,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await prefs.setBool(_keyRememberMe, rememberMe);
    await prefs.setInt(_keyLastActiveMs, nowMs);
    await prefs.setString(_keyUserRole, role);

    if (uid != null && role == 'client') {
      try {
        await _firestore.collection('users').doc(uid).set({
          'rememberMe7Days': rememberMe,
          'lastActiveAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }
  }

  // Mengecek validitas sesi saat aplikasi dibuka dari SplashScreen.
  Future<SessionCheckResult> resolveInitialSession() async {
    User? user = _auth.currentUser;

    if (user == null) {
      try {
        user = await _auth.authStateChanges().first.timeout(
          const Duration(seconds: 3),
        );
      } catch (_) {
        user = _auth.currentUser;
      }
    }

    if (user == null) {
      return const SessionCheckResult(route: SessionRoute.welcome);
    }

    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastActiveMs = prefs.getInt(_keyLastActiveMs);
    final rememberMe = prefs.getBool(_keyRememberMe) ?? false;
    String? savedRole = prefs.getString(_keyUserRole);

    if (savedRole == null) {
      try {
        final userDoc = await _firestore
            .collection('users')
            .doc(user.uid)
            .get();
        if (!userDoc.exists) {
          // Akun Google yang belum menyelesaikan form plat & STNK dikembalikan ke Welcome.
          await logout();
          return const SessionCheckResult(route: SessionRoute.welcome);
        }
        if (userDoc.data()?['role'] != 'admin') {
          savedRole = 'client';
        } else {
          savedRole = 'admin';
        }
      } catch (_) {
        savedRole = 'client';
      }
      await prefs.setString(_keyUserRole, savedRole);
    }

    if (lastActiveMs == null) {
      await prefs.setInt(_keyLastActiveMs, nowMs);
      return SessionCheckResult(
        route: savedRole == 'admin'
            ? SessionRoute.adminDashboard
            : SessionRoute.clientDashboard,
      );
    }

    final elapsed = Duration(milliseconds: nowMs - lastActiveMs);
    final maxDuration = (savedRole == 'client' && rememberMe)
        ? _clientRememberDuration
        : _defaultSessionDuration;

    if (elapsed >= maxDuration) {
      await logout();
      return const SessionCheckResult(
        route: SessionRoute.welcome,
        expired: true,
      );
    }

    await prefs.setInt(_keyLastActiveMs, nowMs);
    if (savedRole == 'client') {
      try {
        await _firestore.collection('users').doc(user.uid).update({
          'lastActiveAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }

    return SessionCheckResult(
      route: savedRole == 'admin'
          ? SessionRoute.adminDashboard
          : SessionRoute.clientDashboard,
    );
  }

  // Logout dari akun yang sedang digunakan dan bersihkan sesi lokal.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyRememberMe);
    await prefs.remove(_keyLastActiveMs);
    await prefs.remove(_keyUserRole);
    await _auth.signOut();
  }
}
