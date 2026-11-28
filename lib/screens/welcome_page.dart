import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'client_login_page.dart';
import 'admin_login_page.dart';

/// ============================================================================
/// HALAMAN WELCOME DENGAN ANIMASI MOTOR INTERAKTIF DI JALAN ASPAL DIAGONAL
/// ============================================================================
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFF8FBFE),
              Color(0xFFEFF5FC),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ── 1. AREA ATAS: ANIMASI PENGENDARA MOTOR DI JALUR ASPAL (LEBAR PENUH) ──
              const SizedBox(
                height: 300,
                width: double.infinity,
                child: MotorcycleStage(),
              ),

              // ── 2. AREA TENGAH & BAWAH: TEKS SAMBUTAN & TOMBOL (CENTERED) ──
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // ── JUDUL UTAMA ──
                          Text(
                            'Selamat Datang di ParkSpot!',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0C223E),
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 6),

                          // ── SUBJUDUL / TAGLINE ──
                          Text(
                            'Smart Parking for Campus',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1976D2),
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // ── DESKRIPSI ──
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'Solusi parkir pintar untuk lingkungan kampus yang lebih tertib dan nyaman.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFF536780),
                                height: 1.45,
                              ),
                            ),
                          ),

                          const SizedBox(height: 32),

                          // ── DUA TOMBOL AKSI UTAMA (USER & ADMIN) ──
                          Column(
                            children: [
                              // Tombol Masuk sebagai User
                              _WelcomePillButton(
                                label: 'Masuk sebagai User',
                                icon: Icons.person_outline_rounded,
                                isPrimary: true,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ClientLoginPage(),
                                    ),
                                  );
                                },
                              ),

                              const SizedBox(height: 14),

                              // Tombol Masuk sebagai Admin
                              _WelcomePillButton(
                                label: 'Masuk sebagai Admin',
                                icon: Icons.shield_outlined,
                                isPrimary: false,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const AdminLoginPage(),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── 3. FOOTER COPYRIGHT ──
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'ParkSpot © 2026',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF8A9BAE),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ============================================================================
/// WIDGET STAGE ANIMASI MOTOR BERANTAI (LOOPING 3 FASE)
/// ============================================================================
class MotorcycleStage extends StatefulWidget {
  const MotorcycleStage({super.key});

  @override
  State<MotorcycleStage> createState() => _MotorcycleStageState();
}

class _MotorcycleStageState extends State<MotorcycleStage>
    with TickerProviderStateMixin {
  // ── KONTROLER ANIMASI BERANTAI (TOTAL 6.2 DETIK) ──
  // Fase 1: Melaju Masuk & Mengerem (~1.8 detik) -> interval [0.00 .. 0.29]
  // Fase 2: Diam / Idle Mesin Menyala (~3.2 detik) -> interval [0.29 .. 0.81]
  // Fase 3: Tancap Gas Keluar Layar (~1.2 detik) -> interval [0.81 .. 1.00]
  late final AnimationController _mainController;

  // Kontroler getaran idle (bobbing mesin) berulang cepat
  late final AnimationController _idleBobbingController;

  // List partikel asap & debu aktif
  final List<_SmokeParticle> _particles = [];
  final math.Random _random = math.Random();
  double _lastSmokeSpawnTime = 0.0;

  static const double _phase1End = 0.29; // ~1.8 detik
  static const double _phase2End = 0.81; // ~3.2 detik (total 5.0s)

  @override
  void initState() {
    super.initState();

    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6200),
    );

    _idleBobbingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    )..repeat(reverse: true);

    _mainController.addListener(_updateParticles);

    // Loop otomatis tanpa henti: setelah Fase 3 selesai langsung ulang Fase 1
    _mainController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _particles.clear();
        _mainController.forward(from: 0.0);
      }
    });

    _mainController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Precache kedua gambar agar transisi animasi mulus tanpa flicker
    precacheImage(const AssetImage('assets/images/bg_parkir.png'), context);
    precacheImage(const AssetImage('assets/images/motor_rider.png'), context);
  }

  @override
  void dispose() {
    _mainController.removeListener(_updateParticles);
    _mainController.dispose();
    _idleBobbingController.dispose();
    super.dispose();
  }

  // ── SISTEM PARTIKEL ASAP & DEBU MENGIKUTI FASE ──
  void _updateParticles() {
    final double value = _mainController.value;

    for (int i = _particles.length - 1; i >= 0; i--) {
      _particles[i].update();
      if (_particles[i].isDead) {
        _particles.removeAt(i);
      }
    }

    if (value <= _phase1End) {
      // Fase 1: Semburan debu & asap tebal di belakang roda saat meluncur
      if (value - _lastSmokeSpawnTime > 0.014) {
        _lastSmokeSpawnTime = value;
        _spawnTireDust(isHeavy: true);
      }
    } else if (value <= _phase2End) {
      // Fase 2: Kepulan asap knalpot tipis berkala saat mesin idle
      if (value - _lastSmokeSpawnTime > 0.048) {
        _lastSmokeSpawnTime = value;
        _spawnExhaustPuff();
      }
    } else {
      // Fase 3: Asap knalpot tebal saat tancap gas berakselerasi
      if (value - _lastSmokeSpawnTime > 0.012) {
        _lastSmokeSpawnTime = value;
        _spawnTireDust(isHeavy: true);
      }
    }
  }

  void _spawnTireDust({required bool isHeavy}) {
    _particles.add(
      _SmokeParticle(
        offset: Offset(
          // Roda belakang motor berada di kanan-bawah gambar
          95.0 + (_random.nextDouble() * 10 - 5),
          120.0 + (_random.nextDouble() * 8 - 4),
        ),
        velocity: Offset(
          2.5 + _random.nextDouble() * 2.0,
          0.5 + (_random.nextDouble() * 1.0 - 0.5),
        ),
        radius: 5.0 + _random.nextDouble() * 5.0,
        maxRadius: 24.0 + _random.nextDouble() * 10.0,
        color: Color.fromRGBO(
          215 + _random.nextInt(30),
          220 + _random.nextInt(25),
          235,
          0.72,
        ),
        lifespan: isHeavy ? 0.040 : 0.028,
      ),
    );
  }

  void _spawnExhaustPuff() {
    _particles.add(
      _SmokeParticle(
        offset: Offset(
          // Knalpot ada di bawah-belakang motor
          105.0 + (_random.nextDouble() * 4 - 2),
          125.0 + (_random.nextDouble() * 4 - 2),
        ),
        velocity: Offset(
          1.2 + _random.nextDouble() * 0.8,
          -0.6 - _random.nextDouble() * 0.6,
        ),
        radius: 4.0 + _random.nextDouble() * 2.5,
        maxRadius: 16.0 + _random.nextDouble() * 6.0,
        color: const Color(0x55C8D8EE),
        lifespan: 0.025,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double stageW = constraints.maxWidth;
        final double stageH = constraints.maxHeight;

        // ── UKURAN MOTOR ──
        const double motorW = 160.0;
        const double motorH = 170.0;

        // ── TITIK BERHENTI MOTOR: di tengah-bawah area stage, tepat di atas permukaan aspal ──
        // Motor berhenti di titik X tengah layar, Y sekitar 60% dari tinggi stage
        // agar terlihat benar-benar duduk di atas jalan aspal diagonal
        final double centerStopX = stageW * 0.50 - motorW / 2;
        final double centerStopY = stageH * 0.60 - motorH;

        // ── TITIK START (kanan-atas, di luar layar mengikuti sudut jalan) ──
        final double startX = centerStopX + stageW * 0.75;
        final double startY = centerStopY - stageH * 0.70;

        // ── TITIK END (kiri-bawah, keluar layar mengikuti sudut jalan) ──
        final double endX = centerStopX - stageW * 0.80;
        final double endY = centerStopY + stageH * 0.65;

        return Stack(
          clipBehavior: Clip.none, // Motor bisa masuk/keluar tanpa terpotong
          children: [
            // ── 1. LAYER DASAR: JALAN ASPAL DIAGONAL (bg_parkir.png) ──
            // Mengisi penuh area stage agar motor benar-benar di atas jalan
            Positioned.fill(
              child: Image.asset(
                'assets/images/bg_parkir.png',
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            ),

            // ── 2. LAYER ANIMASI MOTOR & PARTIKEL BERGERAK ──
            AnimatedBuilder(
              animation: Listenable.merge([
                _mainController,
                _idleBobbingController,
              ]),
              builder: (context, _) {
                final double t = _mainController.value;

                double posX = centerStopX;
                double posY = centerStopY;
                double scale = 1.0;
                double rotation = 0.0;
                bool showSpeedLines = false;

                if (t <= _phase1End) {
                  // ─────────────────────────────────────────────────────────
                  // 🏁 FASE 1: MELAJU MASUK & MENGEREM (~1.8 detik)
                  // Meluncur dari kanan-atas mengikuti sudut aspal diagonal
                  // ─────────────────────────────────────────────────────────
                  final double phaseProgress =
                      Curves.easeOutCubic.transform(t / _phase1End);

                  posX = startX + (centerStopX - startX) * phaseProgress;
                  posY = startY + (centerStopY - startY) * phaseProgress;

                  // Skala membesar saat motor mendekat (efek perspektif)
                  scale = 0.72 + (0.28 * phaseProgress);

                  // Suspensi depan sedikit menunduk saat rem
                  if (phaseProgress > 0.68) {
                    final double brakeDip =
                        math.sin((phaseProgress - 0.68) / 0.32 * math.pi);
                    rotation = -0.04 * brakeDip;
                  }
                  showSpeedLines = phaseProgress < 0.85;
                } else if (t <= _phase2End) {
                  // ─────────────────────────────────────────────────────────
                  // 🛑 FASE 2: DIAM / IDLE MESIN MENYALA (~3.2 detik)
                  // Motor diam di tengah aspal, getaran mesin halus naik-turun
                  // ─────────────────────────────────────────────────────────
                  final double bobbing =
                      math.sin(_idleBobbingController.value * math.pi) * 3.2;

                  posX = centerStopX;
                  posY = centerStopY + bobbing;
                  rotation = (_idleBobbingController.value - 0.5) * 0.006;
                  scale = 1.0;
                  showSpeedLines = false;
                } else {
                  // ─────────────────────────────────────────────────────────
                  // 🚀 FASE 3: TANCAP GAS KELUAR (~1.2 detik)
                  // Akselerasi ke kiri-bawah mengikuti jalur aspal
                  // ─────────────────────────────────────────────────────────
                  final double phaseProgress = Curves.easeInCubic
                      .transform((t - _phase2End) / (1.0 - _phase2End));

                  posX = centerStopX + (endX - centerStopX) * phaseProgress;
                  posY = centerStopY + (endY - centerStopY) * phaseProgress;

                  // Semakin besar saat maju ke depan kamera
                  scale = 1.0 + (0.30 * phaseProgress);

                  // Suspensi mendongak saat tancap gas
                  rotation = 0.045 * math.sin(phaseProgress * math.pi);
                  showSpeedLines = true;
                }

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // PARTIKEL ASAP & SPEED LINES (di belakang/bawah motor)
                    Positioned(
                      left: posX,
                      top: posY,
                      child: CustomPaint(
                        size: Size(motorW, motorH),
                        painter: _SmokeAndSpeedLinesPainter(
                          particles: _particles,
                          origin: Offset(motorW / 2, motorH / 2),
                          showSpeedLines: showSpeedLines,
                        ),
                      ),
                    ),

                    // PENGENDARA MOTOR (motor_rider.png)
                    Positioned(
                      left: posX,
                      top: posY,
                      child: Transform.rotate(
                        angle: rotation,
                        child: Transform.scale(
                          scale: scale,
                          alignment: Alignment.bottomCenter,
                          child: Image.asset(
                            'assets/images/motor_rider.png',
                            width: motorW,
                            height: motorH,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

/// ============================================================================
/// MODEL PARTIKEL ASAP & DEBU
/// ============================================================================
class _SmokeParticle {
  Offset offset;
  final Offset velocity;
  final double radius;
  final double maxRadius;
  final Color color;
  final double lifespan;
  double age = 0.0;

  _SmokeParticle({
    required this.offset,
    required this.velocity,
    required this.radius,
    required this.maxRadius,
    required this.color,
    required this.lifespan,
  });

  void update() {
    offset += velocity;
    age += lifespan;
  }

  bool get isDead => age >= 1.0;
  double get currentRadius => radius + (maxRadius - radius) * age;
  double get currentOpacity => (1.0 - age).clamp(0.0, 1.0);
}

/// ============================================================================
/// CUSTOM PAINTER UNTUK GUMPALAN ASAP & GARIS KECEPATAN (SPEED LINES)
/// ============================================================================
class _SmokeAndSpeedLinesPainter extends CustomPainter {
  final List<_SmokeParticle> particles;
  final Offset origin;
  final bool showSpeedLines;

  _SmokeAndSpeedLinesPainter({
    required this.particles,
    required this.origin,
    required this.showSpeedLines,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Gambar Garis Kecepatan (Speed Lines) saat Fase 1 & 3
    if (showSpeedLines) {
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.60)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      final lineOffsets = [
        const Offset(52, -10),
        const Offset(62, 6),
        const Offset(72, 22),
        const Offset(58, -24),
      ];

      for (int i = 0; i < lineOffsets.length; i++) {
        final start = origin + lineOffsets[i];
        final end = start + Offset(34.0 + (i * 5), -14.0 - (i * 2));
        canvas.drawLine(start, end, linePaint);
      }
    }

    // 2. Gambar Gumpalan Asap & Debu Roda
    for (final p in particles) {
      final particleCenter = origin + p.offset;

      final paint = Paint()
        ..color = p.color.withValues(alpha: p.color.a * p.currentOpacity)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(particleCenter, p.currentRadius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SmokeAndSpeedLinesPainter oldDelegate) => true;
}

/// ============================================================================
/// WIDGET TOMBOL PILL DENGAN EFEK SENTUH (PRESSABLE SCALE)
/// ============================================================================
class _WelcomePillButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onTap;

  const _WelcomePillButton({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  State<_WelcomePillButton> createState() => _WelcomePillButtonState();
}

class _WelcomePillButtonState extends State<_WelcomePillButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF1E78FF);
    const darkNavy = Color(0xFF0C223E);

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeInOut,
        child: Container(
          width: double.infinity,
          height: 54,
          decoration: BoxDecoration(
            color: widget.isPrimary ? primaryBlue : Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: widget.isPrimary
                ? null
                : Border.all(color: darkNavy, width: 1.6),
            boxShadow: widget.isPrimary
                ? [
                    BoxShadow(
                      color: primaryBlue.withValues(alpha: 0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 22),
              Icon(
                widget.icon,
                color: widget.isPrimary ? Colors.white : darkNavy,
                size: 20,
              ),
              Expanded(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: widget.isPrimary ? Colors.white : darkNavy,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(width: 42),
            ],
          ),
        ),
      ),
    );
  }
}
