import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../firebase_options.dart';

/// Handler top-level untuk pesan FCM saat aplikasi di background / tertutup.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Tempelkan Key Pair dari Firebase Console:
  /// Project Settings -> Cloud Messaging -> Web configuration -> Web Push certificates
  static const String webVapidKey =
      'BPL_carXpBDkwdrfw-tsQjVltHIb0kkBhrq2sgIrzfMv4UfJHrFqWDfUEX8ZEhnGYrPyMykrqKheYCNDATGcKxA';

  bool _initialized = false;
  String? _cachedToken;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      // 1. Pastikan browser / perangkat mendukung Firebase Messaging
      final supported = await _messaging.isSupported();
      if (!supported) {
        debugPrint('Browser/perangkat ini tidak mendukung FCM.');
        return;
      }

      // 2. Minta izin notifikasi (dipisah try-catch agar tidak memblokir getToken di Web)
      try {
        final settings = await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        if (settings.authorizationStatus == AuthorizationStatus.denied) {
          debugPrint('Izin notifikasi ditolak oleh pengguna.');
          return;
        }
      } catch (e) {
        debugPrint('Info requestPermission Web: $e');
      }

      // 3. Ambil token perangkat dan simpan ke Firestore
      await _refreshAndSaveToken();

      // 4. Perbarui token otomatis jika Firebase membuat token baru
      _messaging.onTokenRefresh.listen((newToken) async {
        _cachedToken = newToken;
        await _saveTokenToFirestore(newToken);
      });

      // 5. Otomatis tautkan token ke dokumen user setiap kali login
      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user != null) {
          if (_cachedToken != null && _cachedToken!.isNotEmpty) {
            await _saveTokenToFirestore(_cachedToken!);
          } else {
            await _refreshAndSaveToken();
          }
        }
      });

      // 6. Tampilkan banner notifikasi saat aplikasi sedang dibuka (Foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notification = message.notification;
        if (notification == null) return;

        final context = navigatorKey.currentContext;
        if (context == null) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF0C223E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            duration: const Duration(seconds: 4),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (notification.title != null)
                  Text(
                    notification.title!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: Colors.white,
                    ),
                  ),
                if (notification.body != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    notification.body!,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ],
            ),
          ),
        );
      });

      // 7. Tangani saat notifikasi diketuk dari background / terminated
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {});
      await _messaging.getInitialMessage();
    } catch (e) {
      debugPrint('Inisialisasi Push Notification dilewati: $e');
    }
  }

  Future<void> _refreshAndSaveToken() async {
    try {
      String? token;
      if (kIsWeb) {
        if (webVapidKey ==
                'BPL_carXpBDkwdrfw-tsQjVltHIb0kkBhrq2sgIrzfMv4UfJHrFqWDfUEX8ZEhnGYrPyMykrqKheYCNDATGcKxA' ||
            webVapidKey.trim().isEmpty) {
          debugPrint(
            'webVapidKey belum diisi! Isi dengan Key Pair dari Firebase Console.',
          );
          return;
        }
        token = await _messaging.getToken(vapidKey: webVapidKey.trim());
      } else {
        token = await _messaging.getToken();
      }

      if (token != null && token.isNotEmpty) {
        _cachedToken = token;
        debugPrint('FCM Token berhasil didapat.');
        await _saveTokenToFirestore(token);
      }
    } catch (e) {
      debugPrint('Gagal mengambil FCM token: $e');
    }
  }

  /// Menyimpan fcmToken ke users/{uid} dengan merge: true
  /// tanpa mengubah data profil maupun path foto STNK.
  Future<void> _saveTokenToFirestore(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || token.isEmpty) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'fcmUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('FCM Token tersimpan ke users/${user.uid}');
    } catch (e) {
      debugPrint('Gagal menyimpan FCM token ke Firestore: $e');
    }
  }
}
