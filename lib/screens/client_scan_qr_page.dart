import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../theme/app_theme.dart';
import '../widgets/soft_ui.dart';
import '../services/gps_location_service.dart';
import '../constants/parking_location_config.dart';
import '../services/parking_transaction_service.dart';

class ClientScanQRPage extends StatelessWidget {
  const ClientScanQRPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          FadeSlideIn(
            child: const _PulsingScanIcon(),
          ),
          const SizedBox(height: 25),
          FadeSlideIn(
            delay: const Duration(milliseconds: 100),
            child: const Text(
              'Scan QR Parkir',
              style: TextStyle(
                color: AppTheme.darkBlue,
                fontWeight: FontWeight.w700,
                fontSize: 24,
              ),
            ),
          ),
          const SizedBox(height: 10),
          FadeSlideIn(
            delay: const Duration(milliseconds: 150),
            child: const Text(
              'Pindai kode QR di area parkir ICT atau PU '
              'untuk mencatat kendaraan masuk dan keluar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.muted,
                height: 1.6,
                fontSize: 13,
              ),
            ),
          ),

          FadeSlideIn(
            delay: const Duration(milliseconds: 220),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.softBlue,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color: AppTheme.primaryBlue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Validasi Lokasi GPS',
                          style: TextStyle(
                            color: AppTheme.darkBlue,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Pemindaian QR hanya dapat dilakukan '
                          'dalam radius ${ParkingLocationConfig.radiusInMeters.toStringAsFixed(0)} meter '
                          'dari lokasi parkir ICT atau PU.',
                          style: const TextStyle(
                            color: AppTheme.muted,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          FadeSlideIn(
            delay: const Duration(milliseconds: 300),
            child: _ScanOption(
              icon: Icons.login_rounded,
              title: 'Kendaraan Masuk',
              description: 'Catat waktu masuk parkir',
              onTap: () => _openScanner(context, 'MASUK'),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 380),
            child: _ScanOption(
              icon: Icons.logout_rounded,
              title: 'Kendaraan Keluar',
              description: 'Catat waktu keluar parkir',
              onTap: () => _openScanner(context, 'KELUAR'),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Arahkan kamera ke kode QR parkir.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }

  static Future<void> _openScanner(BuildContext context, String action) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => _QRScannerPage(action: action)),
    );

    if (!context.mounted || result == null) return;

    // VALIDASI FORMAT QR
    final parts = result
        .split('|')
        .map((part) => part.trim().toUpperCase())
        .toList();

    final isValid =
        parts.length == 3 &&
        parts[0] == 'PARKSPOT' &&
        ['ICT', 'PU'].contains(parts[1]) &&
        parts[2] == action;

    final messenger = ScaffoldMessenger.of(context);

    if (!isValid) {
      messenger.showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('QR tidak valid atau tidak sesuai aktivitas.'),
        ),
      );
      return;
    }

    final parkingLocation = ParkingLocationConfig.getLocation(parts[1]);

    if (parkingLocation == null) return;

    final gpsService = GpsLocationService();

    try {
      // TAHAP 1: MEMERIKSA GPS
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 30),
          content: Text('Sedang memeriksa lokasi GPS...'),
        ),
      );

      final position = await gpsService.getCurrentPosition();

      final distance = gpsService.calculateDistance(
        currentPosition: position,
        targetLatitude: parkingLocation.latitude,
        targetLongitude: parkingLocation.longitude,
      );

      final isAllowed = gpsService.isWithinRadius(
        distance: distance,
        radiusInMeters: ParkingLocationConfig.radiusInMeters,
      );

      if (!context.mounted) return;

      messenger.hideCurrentSnackBar();

      // TAHAP 2: MENOLAK JIKA DI LUAR RADIUS
      if (!isAllowed) {
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            content: Text(
              'Akses ditolak! Jarak kamu '
              '${distance.round()} meter dari parkiran ${parts[1]}.',
            ),
          ),
        );
        return;
      }

      // TAHAP 3: MENYIMPAN TRANSAKSI FIREBASE
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 30),
          content: Text('Lokasi valid. Sedang menyimpan transaksi...'),
        ),
      );

      final transactionService = ParkingTransactionService();

      if (action == 'MASUK') {
        await transactionService.enterParking(parts[1]);
      } else {
        await transactionService.exitParking(parts[1]);
      }

      if (!context.mounted) return;

      messenger.hideCurrentSnackBar();

      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
          content: Text(
            action == 'MASUK'
                ? 'Berhasil! Kendaraan masuk parkiran ${parts[1]}.'
                : 'Berhasil! Kendaraan keluar parkiran ${parts[1]}.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      messenger.hideCurrentSnackBar();

      String message = error.toString();

      message = message.replaceFirst('Bad state: ', '');

      if (message.contains('permission-denied')) {
        message = 'Akses database ditolak. Periksa Firestore Rules.';
      }

      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
          content: Text(message),
        ),
      );
    }
  }
}

class _QRScannerPage extends StatefulWidget {
  final String action;

  const _QRScannerPage({required this.action});

  @override
  State<_QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<_QRScannerPage> {
  final MobileScannerController _controller = MobileScannerController();

  bool _hasScanned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Scan QR ${widget.action}'),
        backgroundColor: AppTheme.primaryBlue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: (capture) {
                    if (_hasScanned) return;

                    for (final barcode in capture.barcodes) {
                      final value = barcode.rawValue;

                      if (value != null && value.trim().isNotEmpty) {
                        _hasScanned = true;
                        Navigator.pop(context, value);
                        break;
                      }
                    }
                  },
                ),
                const IgnorePointer(
                  child: _ScannerOverlay(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 36,
                  color: AppTheme.primaryBlue,
                ),
                const SizedBox(height: 8),
                Text(
                  'Arahkan kamera ke QR ${widget.action} parkir.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _controller.toggleTorch(),
                  icon: const Icon(Icons.flash_on_rounded),
                  label: const Text('Lampu Flash'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _ScanOption({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      child: Card(
        child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.softBlue,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: AppTheme.primaryBlue, size: 27),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppTheme.darkBlue,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(description),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppTheme.primaryBlue,
        ),
        onTap: onTap,
      ),
      ),
    );
  }
}

// ======================================================
// IKON SCAN DENGAN PULSE LEMBUT
// ======================================================

class _PulsingScanIcon extends StatefulWidget {
  const _PulsingScanIcon();

  @override
  State<_PulsingScanIcon> createState() => _PulsingScanIconState();
}

class _PulsingScanIconState extends State<_PulsingScanIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final value = _controller.value;

        return Container(
          width: 190,
          height: 190,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.softBlue,
                AppTheme.softBlueStrong.withValues(
                  alpha: 0.65 + value * 0.35,
                ),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryBlue.withValues(
                  alpha: 0.10 + value * 0.08,
                ),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        );
      },
      child: const Icon(
        Icons.qr_code_scanner_rounded,
        size: 105,
        color: AppTheme.primaryBlue,
      ),
    );
  }
}

// ======================================================
// OVERLAY SCANNER: BINGKAI + GARIS SCAN BERGERAK
// ======================================================

class _ScannerOverlay extends StatefulWidget {
  const _ScannerOverlay();

  @override
  State<_ScannerOverlay> createState() => _ScannerOverlayState();
}

class _ScannerOverlayState extends State<_ScannerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 250,
        height: 250,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.65),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 18,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Stack(
                children: [
                  Positioned(
                    left: 14,
                    right: 14,
                    top: 12 + _controller.value * 214,
                    child: Container(
                      height: 2.4,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Colors.transparent,
                            AppTheme.primaryBlue,
                            Colors.transparent,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryBlue.withValues(
                              alpha: 0.65,
                            ),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
