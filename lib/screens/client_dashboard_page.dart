
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_theme.dart';
import '../widgets/soft_ui.dart';
import 'client_history_page.dart';
import 'client_profile_page.dart';
import 'client_scan_qr_page.dart';
import 'client_parking_detail_page.dart';

class ClientDashboardPage extends StatefulWidget {
  const ClientDashboardPage({super.key});

  @override
  State<ClientDashboardPage> createState() =>
      _ClientDashboardPageState();
}

class _ClientDashboardPageState
    extends State<ClientDashboardPage> {
  int _selectedIndex = 0;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<DocumentSnapshot<Map<String, dynamic>>> _watchLocation(
    String locationCode,
  ) {
    return _db
        .collection('parking_locations')
        .doc(locationCode)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Beranda',
      'Riwayat Parkir',
      'Scan QR Parkir',
      'Profil Saya',
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppTheme.softBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Image.asset(
                'assets/images/parkspot_logo.png',
                width: 30,
                height: 30,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.25),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: Text(
                _selectedIndex == 0
                    ? 'ParkSpot'
                    : titles[_selectedIndex],
                key: ValueKey<int>(_selectedIndex),
                style: const TextStyle(
                  color: AppTheme.darkBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: _showParkingNotifications,
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: AppTheme.primaryBlue,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: AnimatedIndexedStack(
          index: _selectedIndex,
          children: [
            _buildHome(),
            const ClientHistoryPage(),
            const ClientScanQRPage(),
            const ClientProfilePage(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: AppTheme.softBlue,
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_rounded),
            selectedIcon: Icon(Icons.qr_code_scanner_rounded),
            label: 'Scan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  // MEMBACA ANGKA DARI FIRESTORE
  int _readNumber(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is num) return value.toInt();
    return 0;
  }

  Widget _buildParkingStream({
    required String locationCode,
    required String fallbackName,
  }) {
    return StreamBuilder<
        DocumentSnapshot<Map<String, dynamic>>>(
      stream: _watchLocation(locationCode),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _messageCard(
            'Gagal memuat $fallbackName. Periksa koneksi internet dan Firestore Rules.',
            isError: true,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildParkingShimmer();
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return _messageCard(
            'Data $fallbackName belum ditemukan di Firestore.',
            isError: true,
          );
        }

        final data = snapshot.data!.data()!;
        final name = data['name'] as String? ?? fallbackName;
        final capacity = _readNumber(data, 'capacity');
        final occupied = _readNumber(data, 'occupied');

        if (capacity <= 0 || occupied < 0) {
          return _messageCard(
            'Data kapasitas $fallbackName tidak valid.',
            isError: true,
          );
        }

        final safeOccupied = occupied.clamp(0, capacity);

        return _ParkingCard(
          location: name,
          capacity: capacity,
          occupied: safeOccupied,
        );
      },
    );
  }

  Widget _buildParkingShimmer() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SoftShimmer(
                  width: 44,
                  height: 44,
                  borderRadius: BorderRadius.all(Radius.circular(13)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SoftShimmer(width: 140, height: 14),
                      SizedBox(height: 8),
                      SoftShimmer(width: 90, height: 10),
                    ],
                  ),
                ),
                const SoftShimmer(
                  width: 62,
                  height: 24,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: const [
                Expanded(child: SoftShimmer(height: 34)),
                SizedBox(width: 16),
                Expanded(child: SoftShimmer(height: 34)),
              ],
            ),
            const SizedBox(height: 18),
            const SoftShimmer(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _messageCard(String message, {bool isError = false}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.info_outline,
              color: isError ? Colors.red : AppTheme.primaryBlue,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // NOTIFIKASI BERDASARKAN DATA FIRESTORE
  void _showParkingNotifications() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(
                Icons.notifications_active_rounded,
                color: AppTheme.primaryBlue,
              ),
              SizedBox(width: 10),
              Expanded(child: Text('Informasi Parkir')),
            ],
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildNotificationStream(
                    'ICT',
                    'Parkiran ICT',
                  ),
                  const SizedBox(height: 12),
                  _buildNotificationStream(
                    'PU',
                    'Parkiran PU',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }


Widget _buildNotificationStream(
  String locationCode,
  String fallbackName,
) {
  return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: _db
        .collection('app_settings')
        .doc('parking')
        .snapshots(),
    builder: (context, settingsSnapshot) {
      final settings = settingsSnapshot.data?.data() ?? {};

      final fullParkingLimit =
          settings['fullParkingLimit'] as String? ?? '10%';

      return StreamBuilder<
          DocumentSnapshot<Map<String, dynamic>>>(
        stream: _watchLocation(locationCode),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text('Gagal memuat $fallbackName.');
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Text('$fallbackName belum tersedia.');
          }

          final data = snapshot.data!.data()!;

          final name =
              data['name'] as String? ?? fallbackName;

          final capacity = _readNumber(data, 'capacity');
          final occupied = _readNumber(data, 'occupied');

          if (capacity <= 0 ||
              occupied < 0 ||
              occupied > capacity) {
            return Text('Data $name tidak valid.');
          }

          final available = capacity - occupied;
          final ratio = occupied / capacity;

          // MENENTUKAN BATAS HAMPIR PENUH
          final isAlmostFull = available > 0 &&
              (fullParkingLimit == '5 slot'
                  ? available <= 5
                  : fullParkingLimit == '5%'
                      ? ratio >= 0.95
                      : ratio >= 0.90);

          final status = available == 0
              ? 'PENUH'
              : isAlmostFull
                  ? 'HAMPIR PENUH'
                  : 'MASIH TERSEDIA';

          final color = available == 0
              ? AppTheme.slotOccupied
              : isAlmostFull
                  ? AppTheme.warning
                  : AppTheme.slotAvailable;

          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '$available slot tersedia dari $capacity slot.',
                ),
                const SizedBox(height: 4),
                Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}


  // BERANDA CLIENT
  Widget _buildHome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FadeSlideIn(
            child: SoftGradientCard(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Selamat Datang! 👋',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Cek ketersediaan parkir sebelum berangkat.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            height: 1.5,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.local_parking_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          FadeSlideIn(
            delay: const Duration(milliseconds: 100),
            child: const Text(
              'Ketersediaan Parkir',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.darkBlue,
              ),
            ),
          ),
          const SizedBox(height: 14),

          FadeSlideIn(
            delay: const Duration(milliseconds: 160),
            child: _buildParkingStream(
              locationCode: 'ICT',
              fallbackName: 'Parkiran ICT',
            ),
          ),

          const SizedBox(height: 14),

          FadeSlideIn(
            delay: const Duration(milliseconds: 220),
            child: _buildParkingStream(
              locationCode: 'PU',
              fallbackName: 'Parkiran PU',
            ),
          ),

          const SizedBox(height: 22),

          // KARTU SCAN QR
          FadeSlideIn(
            delay: const Duration(milliseconds: 300),
            child: PressableScale(
              child: SoftGradientCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 30,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Scan QR Parkir',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Catat kendaraan masuk dan keluar '
                      'dengan memindai QR di area parkir.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        height: 1.5,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          setState(() {
                            _selectedIndex = 2;
                          });
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.primaryStrong,
                        ),
                        child: const Text('Mulai Scan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 22),
          FadeSlideIn(
            delay: const Duration(milliseconds: 380),
            child: const Center(
              child: Text(
                'ParkSpot • Smart Parking for Campus',
                style: TextStyle(
                  color: AppTheme.muted,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

// KARTU KETERSEDIAAN PARKIR
class _ParkingCard extends StatelessWidget {
  final String location;
  final int capacity;
  final int occupied;

  const _ParkingCard({
    required this.location,
    required this.capacity,
    required this.occupied,
  });

  @override
  Widget build(BuildContext context) {
    final safeCapacity = capacity > 0 ? capacity : 1;
    final safeOccupied = occupied.clamp(0, safeCapacity);
    final available = safeCapacity - safeOccupied;
    final ratio = safeOccupied / safeCapacity;

    final full = available == 0;
    final almostFull = !full &&
        (ratio >= 0.9 || available <= 5);

    final statusColor = full
        ? AppTheme.slotOccupied
        : almostFull
            ? AppTheme.warning
            : AppTheme.slotAvailable;

    final statusText = full
        ? 'Penuh'
        : almostFull
            ? 'Hampir Penuh'
            : 'Tersedia';

    return PressableScale(
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ParkingDetailPage(
                location: location,
                capacity: safeCapacity,
                occupied: safeOccupied,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.softBlue,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.apartment_rounded,
                      color: AppTheme.primaryBlue,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          location,
                          style: const TextStyle(
                            color: AppTheme.darkBlue,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kapasitas $safeCapacity slot',
                          style: const TextStyle(
                            color: AppTheme.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: _SlotInfo(
                      label: 'Tersedia',
                      value: available,
                      color: AppTheme.slotAvailable,
                    ),
                  ),
                  Expanded(
                    child: _SlotInfo(
                      label: 'Terisi',
                      value: safeOccupied,
                      color: AppTheme.slotOccupied,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SoftProgressBar(
                value: ratio,
                height: 8,
                color: full || almostFull
                    ? statusColor
                    : AppTheme.primaryBlue,
              ),
              const SizedBox(height: 8),
              Text(
                '${(ratio * 100).round()}% kapasitas terisi',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _SlotInfo extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _SlotInfo({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.muted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        AnimatedCounter(
          value: value,
          suffix: ' slot',
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
