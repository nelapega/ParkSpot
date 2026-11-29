import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/gps_location_service.dart';
import '../constants/parking_location_config.dart';
import '../services/parking_transaction_service.dart';

class ClientScanQRPage extends StatefulWidget {
  const ClientScanQRPage({super.key});

  @override
  State<ClientScanQRPage> createState() => _ClientScanQRPageState();
}

class _ClientScanQRPageState extends State<ClientScanQRPage> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );
  final GpsLocationService _gpsService = GpsLocationService();
  final ParkingTransactionService _transactionService =
      ParkingTransactionService();

  bool _isProcessing = false;
  bool _isFlashOn = false;
  String _gpsStatusText = 'Validasi GPS: Radius < 50m';
  Color _gpsStatusColor = const Color(
    0xFF34D399,
  ); // Hijau mint seperti gambar referensi

  @override
  void initState() {
    super.initState();
    _checkInitialGps();
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  // Pengecekan GPS awal di latar belakang
  Future<void> _checkInitialGps() async {
    try {
      final pos = await _gpsService.getCurrentPosition();
      if (!mounted) return;

      // Cek jarak terdekat ke ICT atau PU
      final ictLoc = ParkingLocationConfig.getLocation('ICT');
      final puLoc = ParkingLocationConfig.getLocation('PU');

      double minDistance = double.infinity;
      if (ictLoc != null) {
        final d = _gpsService.calculateDistance(
          currentPosition: pos,
          targetLatitude: ictLoc.latitude,
          targetLongitude: ictLoc.longitude,
        );
        if (d < minDistance) minDistance = d;
      }
      if (puLoc != null) {
        final d = _gpsService.calculateDistance(
          currentPosition: pos,
          targetLatitude: puLoc.latitude,
          targetLongitude: puLoc.longitude,
        );
        if (d < minDistance) minDistance = d;
      }

      setState(() {
        if (minDistance <= ParkingLocationConfig.radiusInMeters) {
          _gpsStatusText = 'GPS Siap: Di Area Parkir (${minDistance.round()}m)';
          _gpsStatusColor = const Color(0xFF34D399);
        } else {
          _gpsStatusText = 'Validasi GPS: Radius < 50m';
          _gpsStatusColor = const Color(0xFF34D399);
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _gpsStatusText = 'Validasi GPS: Radius < 50m';
          _gpsStatusColor = const Color(0xFF34D399);
        });
      }
    }
  }

  // Mengaktifkan atau mematikan lampu senter / flash HP
  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      setState(() {
        _isFlashOn = !_isFlashOn;
      });
    } catch (e) {
      debugPrint('Error toggling torch: $e');
      setState(() {
        _isFlashOn = !_isFlashOn;
      });
    }
  }

  // Handler saat QR terdeteksi oleh kamera
  Future<void> _handleBarcodeDetected(BarcodeCapture capture) async {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue?.trim();
      if (rawValue != null && rawValue.isNotEmpty) {
        _isProcessing = true;
        await _processScannedQR(rawValue);
        break;
      }
    }
  }

  // Memproses QR secara otomatis (Validasi -> GPS -> Masuk/Keluar)
  Future<void> _processScannedQR(String rawValue) async {
    final messenger = ScaffoldMessenger.of(context);

    // Format QR diharapkan: PARKSPOT|LOKASI|AKSI atau PARKSPOT|LOKASI
    final parts = rawValue
        .split('|')
        .map((p) => p.trim().toUpperCase())
        .toList();

    // Validasi dasar
    final bool isParkSpotPrefix = parts.isNotEmpty && parts[0] == 'PARKSPOT';
    String? locationCode;
    String? explicitAction;

    if (isParkSpotPrefix && parts.length >= 2) {
      if (parts[1] == 'ICT' || parts[1] == 'PU') {
        locationCode = parts[1];
      }
      if (parts.length >= 3 && (parts[2] == 'MASUK' || parts[2] == 'KELUAR')) {
        explicitAction = parts[2];
      }
    }

    if (locationCode == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'QR Code tidak valid untuk ParkSpot.',
            style: GoogleFonts.plusJakartaSans(fontSize: 13),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      await Future.delayed(const Duration(seconds: 2));
      _isProcessing = false;
      return;
    }

    final parkingLocation = ParkingLocationConfig.getLocation(locationCode);
    if (parkingLocation == null) {
      _isProcessing = false;
      return;
    }

    try {
      // ── TAHAP 1: VALIDASI LOKASI GPS ──
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Memeriksa lokasi GPS...',
                style: GoogleFonts.plusJakartaSans(fontSize: 13),
              ),
            ],
          ),
          duration: const Duration(seconds: 20),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );

      final position = await _gpsService.getCurrentPosition();
      final distance = _gpsService.calculateDistance(
        currentPosition: position,
        targetLatitude: parkingLocation.latitude,
        targetLongitude: parkingLocation.longitude,
      );

      final isAllowed = _gpsService.isWithinRadius(
        distance: distance,
        radiusInMeters: ParkingLocationConfig.radiusInMeters,
      );

      if (!mounted) return;
      messenger.hideCurrentSnackBar();

      // Tolak jika di luar radius 50 meter
      if (!isAllowed) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Akses ditolak! Jarak kamu ${distance.round()}m dari Parkiran $locationCode (Maksimal 50m).',
              style: GoogleFonts.plusJakartaSans(fontSize: 13),
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
        await Future.delayed(const Duration(seconds: 2));
        _isProcessing = false;
        return;
      }

      // ── TAHAP 2: DETEKSI OTOMATIS MASUK ATAU KELUAR ──
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Lokasi valid! Memproses transaksi parkir...',
                style: GoogleFonts.plusJakartaSans(fontSize: 13),
              ),
            ],
          ),
          duration: const Duration(seconds: 20),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw StateError('Silakan login terlebih dahulu.');
      }

      // Periksa transaksi aktif pengguna di Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();
      final userData = userDoc.data() ?? {};
      final activeTransactionId = userData['activeTransactionId']?.toString();

      String targetAction = 'MASUK';
      if (explicitAction != null) {
        targetAction = explicitAction;
      } else {
        // Otomatis: jika ada parkir aktif -> KELUAR, jika belum -> MASUK
        if (activeTransactionId != null && activeTransactionId.isNotEmpty) {
          targetAction = 'KELUAR';
        } else {
          targetAction = 'MASUK';
        }
      }

      // Jalankan transaksi Firebase
      if (targetAction == 'MASUK') {
        await _transactionService.enterParking(locationCode);
      } else {
        await _transactionService.exitParking(locationCode);
      }

      if (!mounted) return;
      messenger.hideCurrentSnackBar();

      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  targetAction == 'MASUK'
                      ? 'Berhasil! Kendaraan masuk di Parkiran $locationCode.'
                      : 'Berhasil! Kendaraan keluar dari Parkiran $locationCode.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );

      // Tutup halaman scan dan kembali ke dashboard
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();

      String errorMsg = e
          .toString()
          .replaceFirst('Bad state: ', '')
          .replaceFirst('Exception: ', '');
      if (errorMsg.contains('permission-denied')) {
        errorMsg = 'Akses database ditolak. Periksa Firestore Rules.';
      }

      messenger.showSnackBar(
        SnackBar(
          content: Text(errorMsg, style: GoogleFonts.plusJakartaSans(fontSize: 13)),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );

      await Future.delayed(const Duration(seconds: 2));
      _isProcessing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;
          final double screenHeight = constraints.maxHeight;

          // Ukuran dan posisi presisi kotak scan (sejajar tengah layar)
          const double boxSize = 260.0;
          final double boxLeft = (screenWidth - boxSize) / 2;
          // Sedikit naik 15px dari center murni agar seimbang sempurna dengan teks petunjuk di bawah
          final double boxTop = (screenHeight - boxSize) / 2 - 15;

          return Stack(
            fit: StackFit.expand,
            children: [
              // ── 1. KAMERA PEMINDAI QR FULL-SCREEN DENGAN SCAN WINDOW PRESISI ──
              MobileScanner(
                controller: _scannerController,
                scanWindow: Rect.fromLTWH(boxLeft, boxTop, boxSize, boxSize),
                onDetect: _handleBarcodeDetected,
              ),

              // ── 2. OVERLAY GELAP DENGAN LUBANG CUTOUT SEJAJAR KOTAK SCAN ──
              CustomPaint(
                painter: _ScannerCutoutPainter(
                  boxSize: boxSize,
                  boxLeft: boxLeft,
                  boxTop: boxTop,
                ),
              ),

              // ── 3. OVERLAY TENGAH: BINGKAI SUDUT PUTIH & LASER BIRU ──
              Positioned(
                left: boxLeft,
                top: boxTop,
                width: boxSize,
                height: boxSize,
                child: const _ViewfinderWidget(boxSize: boxSize),
              ),

              // ── 4. TEKS PETUNJUK DENGAN JARAK VERTIKAL 28PX DI BAWAH KOTAK ──
              Positioned(
                top: boxTop + boxSize + 28,
                left: 20,
                right: 20,
                child: Text(
                  'Arahkan kamera ke\nQR Code di lokasi parkir',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    height: 1.45,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.70),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
              ),

              // ── 5. OVERLAY BAGIAN ATAS: TOMBOL KEMBALI, JUDUL & INDIKATOR GPS ──
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Baris Tombol Kembali & Judul
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: InkWell(
                                onTap: () => Navigator.maybePop(context),
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.25),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_back,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              'Scan QR Code',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Indikator Validasi GPS
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: Color(0xFF34D399),
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _gpsStatusText,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: _gpsStatusColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── 6. OVERLAY BAWAH: TOMBOL FLASH INTERAKTIF & KETERANGAN OTOMATIS ──
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Tombol Flash di Sebelah Kanan Bawah
                        Align(
                          alignment: Alignment.bottomRight,
                          child: InkWell(
                            onTap: _toggleTorch,
                            borderRadius: BorderRadius.circular(30),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: _isFlashOn
                                    ? const Color(0xFFF59E0B)
                                    : const Color(0xFF1D58D8),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (_isFlashOn
                                            ? const Color(0xFFF59E0B)
                                            : const Color(0xFF1D58D8))
                                        .withValues(alpha: 0.50),
                                    blurRadius: 16,
                                    spreadRadius: _isFlashOn ? 2 : 0,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(
                                _isFlashOn
                                    ? Icons.flash_on_rounded
                                    : Icons.bolt_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Keterangan Otomatis di Paling Bawah
                        Text(
                          'Sistem akan mendeteksi otomatis status masuk atau keluar.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.70),
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.6),
                                blurRadius: 6,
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
          );
        },
      ),
    );
  }
}

// ── VIEWFINDER BINGKAI SUDUT PUTIH DENGAN ANIMASI GARIS PEMINDAI BIRU ──
class _ViewfinderWidget extends StatefulWidget {
  final double boxSize;

  const _ViewfinderWidget({required this.boxSize});

  @override
  State<_ViewfinderWidget> createState() => _ViewfinderWidgetState();
}

class _ViewfinderWidgetState extends State<_ViewfinderWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scanLineController;

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.boxSize,
      height: widget.boxSize,
      child: Stack(
        children: [
          // 4 Sudut Putih Viewfinder Mulus Simetris
          CustomPaint(
            size: Size(widget.boxSize, widget.boxSize),
            painter: _CornerBracketsPainter(),
          ),

          // Garis Pemindai Tipis Berwarna Biru dengan Animasi Naik-Turun
          AnimatedBuilder(
            animation: _scanLineController,
            builder: (context, _) {
              final double topPos =
                  16 + _scanLineController.value * (widget.boxSize - 32);

              return Positioned(
                top: topPos,
                left: 14,
                right: 14,
                child: Container(
                  height: 2.2,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Colors.transparent,
                        Color(0xFF38BDF8),
                        Color(0xFF60A5FA),
                        Color(0xFF38BDF8),
                        Colors.transparent,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.85),
                        blurRadius: 10,
                        spreadRadius: 1.5,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── PELUKIS 4 SUDUT PUTIH MEMBULAT (CORNER BRACKETS) MULUS & SIMETRIS ──
class _CornerBracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 5.0;
    const double cornerLength = 46.0;
    const double radius = 22.0;

    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;

    // 1. Sudut Kiri Atas (Top-Left): dari sisi kiri ke atas melengkung ke dalam
    final pathTL = Path()
      ..moveTo(0, cornerLength)
      ..lineTo(0, radius)
      ..arcToPoint(
        const Offset(radius, 0),
        radius: const Radius.circular(radius),
        clockwise: true,
      )
      ..lineTo(cornerLength, 0);
    canvas.drawPath(pathTL, paint);

    // 2. Sudut Kanan Atas (Top-Right): dari atas ke sisi kanan melengkung ke dalam
    final pathTR = Path()
      ..moveTo(w - cornerLength, 0)
      ..lineTo(w - radius, 0)
      ..arcToPoint(
        Offset(w, radius),
        radius: const Radius.circular(radius),
        clockwise: true,
      )
      ..lineTo(w, cornerLength);
    canvas.drawPath(pathTR, paint);

    // 3. Sudut Kanan Bawah (Bottom-Right): dari sisi kanan ke bawah melengkung mulus ke dalam
    final pathBR = Path()
      ..moveTo(w, h - cornerLength)
      ..lineTo(w, h - radius)
      ..arcToPoint(
        Offset(w - radius, h),
        radius: const Radius.circular(radius),
        clockwise: true,
      )
      ..lineTo(w - cornerLength, h);
    canvas.drawPath(pathBR, paint);

    // 4. Sudut Kiri Bawah (Bottom-Left): dari bawah ke sisi kiri melengkung mulus ke dalam
    final pathBL = Path()
      ..moveTo(cornerLength, h)
      ..lineTo(radius, h)
      ..arcToPoint(
        Offset(0, h - radius),
        radius: const Radius.circular(radius),
        clockwise: true,
      )
      ..lineTo(0, h - cornerLength);
    canvas.drawPath(pathBL, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── PELUKIS OVERLAY GELAP DENGAN LUBANG CUTOUT SEJAJAR PRESISI ──
class _ScannerCutoutPainter extends CustomPainter {
  final double boxSize;
  final double boxLeft;
  final double boxTop;

  const _ScannerCutoutPainter({
    required this.boxSize,
    required this.boxLeft,
    required this.boxTop,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45);

    final fullRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final cutoutRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(boxLeft, boxTop, boxSize, boxSize),
      const Radius.circular(22),
    );

    final path = Path()
      ..addRect(fullRect)
      ..addRRect(cutoutRRect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, backgroundPaint);
  }

  @override
  bool shouldRepaint(covariant _ScannerCutoutPainter oldDelegate) {
    return oldDelegate.boxSize != boxSize ||
        oldDelegate.boxLeft != boxLeft ||
        oldDelegate.boxTop != boxTop;
  }
}
