import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import 'admin_dashboard_page.dart';
import 'client_dashboard_page.dart';
import 'welcome_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _floatingController;

  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _slideAnimation;

  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();

    // Set status bar transparan dengan icon putih
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );

    // Animasi kemunculan awal (fade, scale, & slide up lembut)
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutBack),
    );

    _slideAnimation = Tween<double>(begin: 18.0, end: 0.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutCubic),
    );

    // Animasi mengambang / pulsing lembut logo
    _floatingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _entranceController.forward();
    _checkSessionAndNavigate();
  }

  Future<void> _checkSessionAndNavigate() async {
    // Jalankan animasi splash minimal 3 detik bersamaan dengan pengecekan sesi.
    final results = await Future.wait([
      Future.delayed(const Duration(seconds: 3)),
      _authService.resolveInitialSession(),
    ]);

    if (!mounted) return;

    final sessionResult = results[1] as SessionCheckResult;

    Widget targetPage;
    switch (sessionResult.route) {
      case SessionRoute.clientDashboard:
        targetPage = const ClientDashboardPage();
        break;
      case SessionRoute.adminDashboard:
        targetPage = const AdminDashboardPage();
        break;
      case SessionRoute.welcome:
        targetPage = const WelcomePage();
        break;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => targetPage,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 600),
      ),
    );

    if (sessionResult.expired && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sesi login kamu telah berakhir. Silakan masuk kembali.',
            style: GoogleFonts.plusJakartaSans(fontSize: 13),
          ),
          backgroundColor: const Color(0xFF0C223E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _floatingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C1F3D),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── 1. BACKGROUND FOTO GEDUNG TEKNOKRAT ──
          Image.asset(
            'assets/images/splash_bg.jpg',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),

          // ── 2. OVERLAY WARNA BIRU GELAP / TWILIGHT ──
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF122E58).withValues(alpha: 0.38),
                  const Color(0xFF0B1B34).withValues(alpha: 0.58),
                ],
              ),
            ),
          ),

          // ── 3. KONTEN LOGO & TEKS DENGAN ANIMASI ──
          SafeArea(
            child: Center(
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _entranceController,
                  _floatingController,
                ]),
                builder: (context, child) {
                  // Floating offset naik-turun halus (±4 pixel)
                  final floatOffset =
                      math.sin(_floatingController.value * math.pi) * 4.0;

                  return FadeTransition(
                    opacity: _fadeAnimation,
                    child: Transform.translate(
                      offset: Offset(0, _slideAnimation.value - floatOffset),
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: child,
                      ),
                    ),
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // LOGO PIN PARKIRAN DENGAN GLOW HALUS
                    AnimatedBuilder(
                      animation: _floatingController,
                      builder: (context, child) {
                        final glowScale =
                            0.90 + (_floatingController.value * 0.20);
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            // Efek radial glow lembut di belakang logo
                            Transform.scale(
                              scale: glowScale,
                              child: Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      const Color(
                                        0xFF2979FF,
                                      ).withValues(alpha: 0.35),
                                      const Color(
                                        0xFF2979FF,
                                      ).withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            child!,
                          ],
                        );
                      },
                      child: Image.asset(
                        'assets/images/parkspot_logo.png',
                        width: 150,
                        height: 150,
                        fit: BoxFit.contain,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // TEKS JUDUL "ParkSpot"
                    Text(
                      'ParkSpot',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 50,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.5,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 6),

                    // SUBTITLE "Smart Parking,\nSmarter Campus"
                    Text(
                      'Smart Parking,\nSmarter Campus',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.95),
                        height: 1.35,
                        letterSpacing: 0.3,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
