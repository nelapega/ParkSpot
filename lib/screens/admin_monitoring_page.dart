import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

// =====================================================
// SUB-HALAMAN MONITORING PARKIR (dengan back button)
// =====================================================

class AdminMonitoringPage extends StatefulWidget {
  /// Lokasi awal yang aktif saat halaman dibuka: 'ICT' atau 'PU'.
  final String initialLocation;

  const AdminMonitoringPage({super.key, this.initialLocation = 'ICT'});

  @override
  State<AdminMonitoringPage> createState() => _AdminMonitoringPageState();
}

class _AdminMonitoringPageState extends State<AdminMonitoringPage> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialLocation.toUpperCase() == 'PU' ? 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('parking_locations')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryBlue),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 45,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Gagal memuat data parkiran.',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkBlue,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Periksa koneksi internet dan aturan akses Firebase.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          color: AppTheme.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => setState(() {}),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final documents = {
              for (final document in snapshot.data!.docs)
                document.id: document.data(),
            };

            final ictData = _readParkingData(
              documents['ICT'],
              location: 'Parkiran ICT',
            );
            final puData = _readParkingData(
              documents['PU'],
              location: 'Parkiran PU',
            );

            final ictCap = ictData?.capacity ?? 0;
            final ictOcc = ictData?.occupied ?? 0;
            final puCap = puData?.capacity ?? 0;
            final puOcc = puData?.occupied ?? 0;

            final hasAnyData = ictCap > 0 || puCap > 0;
            final totalCapacity = ictCap + puCap;
            final totalOccupied = ictOcc + puOcc;
            final totalAvailable = (totalCapacity - totalOccupied).clamp(
              0,
              totalCapacity,
            );

            final activeData = _selectedTab == 0 ? ictData : puData;
            final activeLocationName =
                _selectedTab == 0 ? 'Parkiran ICT' : 'Parkiran PU';

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── 1. HEADER DENGAN TOMBOL BACK ──────────────────
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Tombol panah kembali
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              size: 20,
                              color: Color(0xFF0C223E),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Monitoring Parkir',
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF0C223E),
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 52),
                    child: Text(
                      hasAnyData
                          ? 'Total: $totalCapacity Slot • Tersedia: $totalAvailable'
                          : 'Data kapasitas belum tersedia',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF64748B),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── 2. SEGMENTED TAB SWITCHER ──────────────────────
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0C223E).withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _buildSegmentTab(index: 0, label: 'Parkiran ICT'),
                        _buildSegmentTab(index: 1, label: 'Parkiran PU'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ── 3. KARTU MONITORING UTAMA + CIRCULAR GAUGE ─────
                  _MonitoringMainCard(
                    data: activeData,
                    fallbackLocation: activeLocationName,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSegmentTab({required int index, required String label}) {
    final bool isSelected = _selectedTab == index;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_selectedTab == index) return;
          setState(() => _selectedTab = index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF1258C7) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : const Color(0xFF0C223E),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================
// MEMBACA DATA PARKIR DARI FIRESTORE
// =====================================

_ParkingData? _readParkingData(
  Map<String, dynamic>? data, {
  required String location,
}) {
  if (data == null ||
      !data.containsKey('capacity') ||
      !data.containsKey('occupied')) {
    return null;
  }

  final capacity = _toInt(data['capacity']);
  final rawOccupied = _toInt(data['occupied']);
  final occupied = capacity > 0 ? rawOccupied.clamp(0, capacity).toInt() : 0;

  return _ParkingData(
    name: data['name']?.toString() ?? location,
    capacity: capacity,
    occupied: occupied,
  );
}

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

class _ParkingData {
  final String name;
  final int capacity;
  final int occupied;

  const _ParkingData({
    required this.name,
    required this.capacity,
    required this.occupied,
  });
}

// =====================================
// KARTU MONITORING UTAMA
// =====================================

class _MonitoringMainCard extends StatelessWidget {
  final _ParkingData? data;
  final String fallbackLocation;

  const _MonitoringMainCard({
    required this.data,
    required this.fallbackLocation,
  });

  @override
  Widget build(BuildContext context) {
    final capacity = data?.capacity ?? 0;
    final occupied = data?.occupied ?? 0;
    final available = capacity > 0 ? capacity - occupied : 0;
    final hasData = data != null && capacity > 0;
    final ratio = hasData ? (occupied / capacity).clamp(0.0, 1.0) : 0.0;
    final percentage = (ratio * 100).round();

    final bool isFull = hasData && available <= 0;
    final bool isAlmostFull = hasData && !isFull && ratio >= 0.90;

    final String statusText;
    final Color statusTextColor;
    final Color statusBgColor;
    final Color gaugeColor;

    if (!hasData) {
      statusText = 'Belum Ada Data';
      statusTextColor = const Color(0xFF64748B);
      statusBgColor = const Color(0xFFF1F5F9);
      gaugeColor = const Color(0xFF94A3B8);
    } else if (isFull) {
      statusText = 'Penuh';
      statusTextColor = const Color(0xFFDC2626);
      statusBgColor = const Color(0xFFFEE2E2);
      gaugeColor = const Color(0xFFDC2626);
    } else if (isAlmostFull) {
      statusText = 'Hampir Penuh';
      statusTextColor = const Color(0xFFD97706);
      statusBgColor = const Color(0xFFFEF3C7);
      gaugeColor = const Color(0xFFF59E0B);
    } else {
      statusText = 'Kondisi Normal';
      statusTextColor = const Color(0xFF16A34A);
      statusBgColor = const Color(0xFFE6F7EF);
      gaugeColor = const Color(0xFF16A34A);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8EEF8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0C223E).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Baris Atas Kartu ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data?.name ?? fallbackLocation,
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF0C223E),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Kapasitas $capacity Slot',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF64748B),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusBgColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusText,
                  style: GoogleFonts.plusJakartaSans(
                    color: statusTextColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ── Bagian Tengah: Circular Progress Gauge ──
          SizedBox(
            width: 176,
            height: 176,
            child: CustomPaint(
              painter: _CircularGaugePainter(
                progress: ratio,
                progressColor: gaugeColor,
                trackColor: const Color(0xFFE8EEF8),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$percentage%',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF0C223E),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$occupied / $capacity',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF0C223E),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Terisi',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF64748B),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 26),

          // ── Detail 3 Angka Sejajar ──
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _DetailStatColumn(
                    label: 'Terisi',
                    value: occupied,
                    background: const Color(0xFFFFF0E7),
                    badgeChild: const Icon(
                      Icons.two_wheeler_rounded,
                      color: Color(0xFFDB6B32),
                      size: 19,
                    ),
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 6,
                  endIndent: 6,
                  color: Color(0xFFE8EEF8),
                ),
                Expanded(
                  child: _DetailStatColumn(
                    label: 'Tersedia',
                    value: available,
                    background: const Color(0xFFE6F7EF),
                    badgeChild: const Icon(
                      Icons.check_circle_outline_rounded,
                      color: Color(0xFF16A34A),
                      size: 19,
                    ),
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 6,
                  endIndent: 6,
                  color: Color(0xFFE8EEF8),
                ),
                Expanded(
                  child: _DetailStatColumn(
                    label: 'Kapasitas',
                    value: capacity,
                    background: const Color(0xFFEAF2FF),
                    badgeChild: Text(
                      'P',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF1258C7),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 14),

          // ── Legend 1 Baris ──
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _LegendDot(color: Color(0xFF16A34A), label: 'Tersedia'),
              _LegendDot(color: Color(0xFFF59E0B), label: 'Hampir Penuh'),
              _LegendDot(color: Color(0xFFDC2626), label: 'Penuh'),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailStatColumn extends StatelessWidget {
  final String label;
  final int value;
  final Color background;
  final Widget badgeChild;

  const _DetailStatColumn({
    required this.label,
    required this.value,
    required this.background,
    required this.badgeChild,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: badgeChild,
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF64748B),
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$value',
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF0C223E),
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF475569),
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// =====================================
// PAINTER CIRCULAR PROGRESS GAUGE
// =====================================

class _CircularGaugePainter extends CustomPainter {
  final double progress;
  final Color progressColor;
  final Color trackColor;

  const _CircularGaugePainter({
    required this.progress,
    required this.progressColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final progressPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
      canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CircularGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.trackColor != trackColor;
  }
}
