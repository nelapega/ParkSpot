import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'client_login_page.dart';
import 'admin_login_page.dart';

// ===========================================================================
// WELCOME PAGE
// ===========================================================================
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
            colors: [Color(0xFFF8FBFF), Color(0xFFEEF4FF)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ── ANIMASI MOTOR DI ATAS ──
              const SizedBox(
                height: 260,
                width: double.infinity,
                child: MotorcycleStage(),
              ),

              // ── TEKS & TOMBOL ──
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
                          Text(
                            'Selamat Datang di ParkSpot!',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0C223E),
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Smart Parking for Campus',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1258C7),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'Solusi parkir pintar untuk lingkungan kampus yang lebih tertib dan nyaman.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                color: const Color(0xFF536780),
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          _WelcomePillButton(
                            label: 'Masuk sebagai User',
                            icon: Icons.person_outline_rounded,
                            isPrimary: true,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const ClientLoginPage()),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _WelcomePillButton(
                            label: 'Masuk sebagai Admin',
                            icon: Icons.shield_outlined,
                            isPrimary: false,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const AdminLoginPage()),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── FOOTER ──
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'ParkSpot © 2026',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: const Color(0xFF94A3B8),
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

// ===========================================================================
// MOTORCYCLE STAGE  — Animasi 3-fase looping
// ===========================================================================
class MotorcycleStage extends StatefulWidget {
  const MotorcycleStage({super.key});

  @override
  State<MotorcycleStage> createState() => _MotorcycleStageState();
}

class _MotorcycleStageState extends State<MotorcycleStage>
    with TickerProviderStateMixin {
  // ── Fase timing (nilai 0.0 – 1.0 dalam satu loop 6.2 detik) ──
  static const double _phase1End = 0.29; // masuk & rem  (~1.8 s)
  static const double _phase2End = 0.81; // idle diam    (~3.2 s)
  // fase3: 0.81 – 1.00                   // tancap gas   (~1.2 s)

  late final AnimationController _main;
  late final AnimationController _bob; // idle bobbing

  final List<_Particle> _particles = [];
  final math.Random _rng = math.Random();
  double _lastSpawn = 0.0;

  @override
  void initState() {
    super.initState();

    _main = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6200),
    )
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          _particles.clear();
          _lastSpawn = 0.0;
          _main.forward(from: 0.0);
        }
      })
      ..forward();

    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(
        const AssetImage('assets/images/motor_rider.png'), context);
  }

  @override
  void dispose() {
    _main
      ..removeListener(_tick)
      ..dispose();
    _bob.dispose();
    super.dispose();
  }

  // ── Particle tick ──
  void _tick() {
    final double t = _main.value;
    if (t < _lastSpawn) _lastSpawn = t; // reset saat loop

    _particles.removeWhere((p) => p.isDead);
    for (final p in _particles) {
      p.update();
    }

    final bool spawnDust =
        (t <= _phase1End && t <= _phase1End * 0.85) || t > _phase2End;
    if (spawnDust && t - _lastSpawn > 0.013) {
      _lastSpawn = t;
      _spawnSmoke();
    }
  }

  void _spawnSmoke() {
    _particles.add(_Particle(
      offset: Offset(
        105.0 + (_rng.nextDouble() * 12 - 6),
        115.0 + (_rng.nextDouble() * 8 - 4),
      ),
      velocity: Offset(
        2.2 + _rng.nextDouble() * 1.5,
        -0.6 + (_rng.nextDouble() * 0.6 - 0.3),
      ),
      startRadius: 4.0,
      endRadius: 20.0 + _rng.nextDouble() * 10,
      color: const Color.fromRGBO(210, 220, 235, 0.5),
      lifespan: 0.022,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double W = constraints.maxWidth;
        final double H = constraints.maxHeight;

        // ── Ukuran motor ──
        const double mW = 155.0;
        const double mH = 165.0;

        // ── Posisi berhenti di tengah, roda duduk di atas aspal ──
        final double stopX = W * 0.42 - mW / 2;
        final double stopY = H * 0.80 - mH + 8; // roda tepat di aspal pada titik stop

        // ── Kemiringan jalur aspal diagonal ──
        // Kiri (X=0): tengah jalan = (0.98 + 0.72) / 2 * H = 0.85 * H
        // Kanan (X=W): tengah jalan = (0.72 + 0.42) / 2 * H = 0.57 * H
        final double midY1 = (0.98 + 0.72) / 2 * H;
        final double midY2 = (0.72 + 0.42) / 2 * H;
        final double slope = (midY2 - midY1) / W; // negatif: semakin ke kanan semakin ke atas
        final double roadAngle = math.atan2(midY2 - midY1, W);

        // Masuk dari kanan-atas, keluar ke kiri-bawah mengikuti kemiringan aspal
        final double startX = W + mW * 0.2;
        final double startY = stopY + slope * (startX - stopX);

        final double endX = -mW * 1.2;
        final double endY = stopY + slope * (endX - stopX);

        return AnimatedBuilder(
          animation: Listenable.merge([_main, _bob]),
          builder: (context, _) {
            final double t = _main.value;

            double posX = stopX;
            double posY = stopY;
            double scale = 1.0;
            double rotate = 0.0;
            double opacity = 1.0;
            bool speedLines = false;

            // ── FASE 1: Masuk dari kanan-atas & mengerem di aspal ──
            if (t <= _phase1End) {
              final double p =
                  Curves.easeOutCubic.transform(t / _phase1End);
              posX = startX + (stopX - startX) * p;
              posY = startY + (stopY - startY) * p;
              speedLines = p < 0.90;
              opacity = (p / 0.12).clamp(0.0, 1.0);
              if (p > 0.70) {
                rotate = -0.025 *
                    math.sin((p - 0.70) / 0.30 * math.pi);
              }

              // ── FASE 2: Idle mesin menyala di tengah jalan ──
            } else if (t <= _phase2End) {
              final double bob =
                  math.sin(_bob.value * math.pi) * 2.5;
              posX = stopX;
              posY = stopY + bob;
              rotate = (_bob.value - 0.5) * 0.005;

              // ── FASE 3: Tancap gas melesat serong keluar ke kiri-bawah ──
            } else {
              final double p = Curves.easeInCubic
                  .transform((t - _phase2End) / (1.0 - _phase2End));
              posX = stopX + (endX - stopX) * p;
              posY = stopY + (endY - stopY) * p;
              scale = 1.0 + 0.03 * p;
              speedLines = true;
              opacity =
                  (1.0 - ((p - 0.86) / 0.14)).clamp(0.0, 1.0);
            }

            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // 1. JALAN ASPAL DIAGONAL (Custom Painter)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _DiagonalRoadPainter(
                      scrollOffset: _roadScroll(t),
                    ),
                  ),
                ),

                // 2. PARTIKEL ASAP
                if (opacity > 0.01)
                  Positioned(
                    left: posX,
                    top: posY,
                    child: CustomPaint(
                      size: const Size(mW, mH),
                      painter: _SmokePainter(
                        particles: _particles,
                        showSpeedLines: speedLines,
                      ),
                    ),
                  ),

                // 3. BAYANGAN BAWAH MOTOR MENGIKUTI POSISI RODA
                if (opacity > 0.01)
                  Positioned(
                    left: posX + mW * 0.15,
                    top: posY + mH - 12,
                    width: mW * 0.70,
                    height: 8,
                    child: Opacity(
                      opacity: opacity * 0.35,
                      child: Transform.rotate(
                        angle: roadAngle,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B2A3A),
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                      ),
                    ),
                  ),

                // 4. GAMBAR MOTOR
                Positioned(
                  left: posX,
                  top: posY,
                  child: Opacity(
                    opacity: opacity,
                    child: Transform.rotate(
                      angle: rotate,
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.bottomCenter,
                        child: Image.asset(
                          'assets/images/motor_rider.png',
                          width: mW,
                          height: mH,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Scroll offset untuk marka jalan bergerak
  double _roadScroll(double t) {
    if (t <= _phase1End) return (t / _phase1End) * 280.0;
    if (t <= _phase2End) return 280.0;
    return 280.0 + ((t - _phase2End) / (1.0 - _phase2End)) * 260.0;
  }
}

// ===========================================================================
// DIAGONAL ROAD PAINTER  — persis seperti referensi
// ===========================================================================
class _DiagonalRoadPainter extends CustomPainter {
  final double scrollOffset;

  const _DiagonalRoadPainter({this.scrollOffset = 0.0});

  @override
  void paint(Canvas canvas, Size size) {
    final W = size.width;
    final H = size.height;

    // ── Jalan aspal diagonal (kiri-bawah → kanan-atas) ──
    // Kiri lebih turun, kanan lebih serong ke atas agar miring terasa kuat
    final double bottomY1 = H * 0.98; // tepi kiri-bawah  (sangat bawah)
    final double bottomY2 = H * 0.72; // tepi kanan-bawah (lebih tinggi/serong)
    final double topY1    = H * 0.72; // tepi kiri-atas
    final double topY2    = H * 0.42; // tepi kanan-atas  (serong tinggi)

    final Path road = Path()
      ..moveTo(0,  bottomY1)
      ..lineTo(W,  bottomY2)
      ..lineTo(W,  topY2)
      ..lineTo(0,  topY1)
      ..close();

    // ── Cat aspal ──
    final roadPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          const Color(0xFF5A6B80),
          const Color(0xFF94A3B8),
        ],
      ).createShader(Rect.fromLTWH(0, topY2, W, bottomY1 - topY2));

    canvas.drawPath(road, roadPaint);

    // ── Gradasi tepi atas agar berbaur dengan background ──
    final Paint fadeTop = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFF8FBFF).withValues(alpha: 1.0),
          const Color(0xFFF8FBFF).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topY2 - 30, W, 50));
    final Path fadeRectTop = Path()
      ..addRect(Rect.fromLTWH(0, topY2 - 30, W, 50));
    canvas.drawPath(fadeRectTop, fadeTop);

    // ── Gradasi tepi bawah ──
    final Paint fadeBot = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          const Color(0xFFEEF4FF).withValues(alpha: 1.0),
          const Color(0xFFEEF4FF).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, bottomY1 - 20, W, 36));
    final Path fadeRectBot = Path()
      ..addRect(Rect.fromLTWH(0, bottomY1 - 20, W, 40));
    canvas.drawPath(fadeRectBot, fadeBot);

    // ── Garis kuning tengah jalan (diagonal) ──
    final double midY1 = (bottomY1 + topY1) / 2; // tengah kiri
    final double midY2 = (bottomY2 + topY2) / 2; // tengah kanan

    // arah jalan (vektor) untuk menghitung offset tegak lurus
    final double dx = W;
    final double dy = midY2 - midY1;
    final double len = math.sqrt(dx * dx + dy * dy);
    final double ux = dx / len; // unit vektor
    final double uy = dy / len;

    final Paint yellowLine = Paint()
      ..color = const Color(0xFFFFCC00).withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(0, midY1),
      Offset(W, midY2),
      yellowLine,
    );

    // ── Marka putih putus-putus bergerak ──
    // Kita gambar sepanjang garis tengah, offset ke bawah sedikit
    const double dashLen = 28.0;
    const double gapLen = 20.0;
    const double period = dashLen + gapLen;

    final Paint whiteDash = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    // offset tegak lurus ke bawah dari garis tengah (dalam arah normal jalan)
    // normal = (-uy, ux)
    final double offsetDist = (bottomY1 - topY1) * 0.22;
    final double nx = -uy * offsetDist;
    final double ny =  ux * offsetDist;

    // titik awal & akhir garis marka bawah
    final Offset markStart = Offset(0 + nx, midY1 + ny);
    final Offset markEnd   = Offset(W  + nx, midY2 + ny);
    final double markLen   =
        math.sqrt((markEnd.dx - markStart.dx) * (markEnd.dx - markStart.dx) +
            (markEnd.dy - markStart.dy) * (markEnd.dy - markStart.dy));

    final double shift = scrollOffset % period;
    for (double d = -period + shift; d < markLen + period; d += period) {
      final double t0 = d / markLen;
      final double t1 = (d + dashLen) / markLen;
      if (t1 < 0 || t0 > 1) continue;
      final double ct0 = t0.clamp(0.0, 1.0);
      final double ct1 = t1.clamp(0.0, 1.0);

      final Offset p0 = Offset(
        markStart.dx + (markEnd.dx - markStart.dx) * ct0,
        markStart.dy + (markEnd.dy - markStart.dy) * ct0,
      );
      final Offset p1 = Offset(
        markStart.dx + (markEnd.dx - markStart.dx) * ct1,
        markStart.dy + (markEnd.dy - markStart.dy) * ct1,
      );
      canvas.drawLine(p0, p1, whiteDash);
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalRoadPainter old) =>
      old.scrollOffset != scrollOffset;
}

// ===========================================================================
// SMOKE / SPEED-LINES PAINTER
// ===========================================================================
class _SmokePainter extends CustomPainter {
  final List<_Particle> particles;
  final bool showSpeedLines;

  _SmokePainter({required this.particles, required this.showSpeedLines});

  @override
  void paint(Canvas canvas, Size size) {
    // Speed lines
    if (showSpeedLines) {
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      final offsets = [
        const Offset(55, -8),
        const Offset(65, 8),
        const Offset(75, 24),
        const Offset(60, -22),
      ];
      for (int i = 0; i < offsets.length; i++) {
        final s = offsets[i];
        final e = s + Offset(32.0 + i * 5, -10.0 - i * 2);
        canvas.drawLine(s, e, linePaint);
      }
    }

    // Smoke particles
    final smokePaint = Paint()..style = PaintingStyle.fill;
    for (final p in particles) {
      smokePaint.color = p.color.withValues(alpha:
          (p.color.a * (1.0 - p.age)).clamp(0.0, 1.0));
      canvas.drawCircle(p.offset, p.currentRadius, smokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SmokePainter old) => true;
}

// ===========================================================================
// PARTICLE MODEL
// ===========================================================================
class _Particle {
  Offset offset;
  final Offset velocity;
  final double startRadius;
  final double endRadius;
  final Color color;
  final double lifespan; // delta per tick
  double age = 0.0;

  _Particle({
    required this.offset,
    required this.velocity,
    required this.startRadius,
    required this.endRadius,
    required this.color,
    required this.lifespan,
  });

  void update() {
    offset += velocity;
    age = (age + lifespan).clamp(0.0, 1.0);
  }

  bool get isDead => age >= 1.0;
  double get currentRadius => startRadius + (endRadius - startRadius) * age;
}

// ===========================================================================
// PILL BUTTON
// ===========================================================================
class _WelcomePillButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              isPrimary ? const Color(0xFF1258C7) : Colors.white,
          foregroundColor:
              isPrimary ? Colors.white : const Color(0xFF1258C7),
          elevation: isPrimary ? 4 : 0,
          shadowColor: const Color(0xFF1258C7).withValues(alpha: 0.28),
          side: isPrimary
              ? BorderSide.none
              : const BorderSide(color: Color(0xFF1258C7), width: 1.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(32),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 10),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
