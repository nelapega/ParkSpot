import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'client_history_page.dart';
import 'client_profile_page.dart';
import 'client_scan_qr_page.dart';

class ClientDashboardPage extends StatefulWidget {
  const ClientDashboardPage({super.key});

  @override
  State<ClientDashboardPage> createState() => _ClientDashboardPageState();
}

class _ClientDashboardPageState extends State<ClientDashboardPage> {
  int _selectedIndex = 0;

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<DocumentSnapshot> _watchLocation(String locationCode) {
    return _db.collection('parking_locations').doc(locationCode).snapshots();
  }

  Map _readDocData(DocumentSnapshot? doc) {
    final raw = doc?.data();
    if (raw is Map) return raw;
    return const {};
  }

  // Membaca angka aman dari Firestore
  int _readNumber(Map data, String key) {
    final value = data[key];
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  // Mengecek apakah kapasitas lokasi sudah menyentuh batas pengaturan Admin
  bool _reachesParkingLimit({
    required int capacity,
    required int occupied,
    required int available,
    required String limitSetting,
  }) {
    if (capacity <= 0) return false;
    if (limitSetting == '5 slot') return available <= 5;
    if (limitSetting == '5%') return occupied / capacity >= 0.95;
    return occupied / capacity >= 0.90;
  }

  // Tombol lonceng dengan titik merah otomatis saat parkiran penuh / hampir penuh
  Widget _buildNotificationBellButton() {
    return StreamBuilder(
      stream: _db.collection('app_settings').doc('parking').snapshots(),
      builder: (context, settingsSnap) {
        final settings = _readDocData(settingsSnap.data);
        final notificationsEnabled =
            settings['notificationsEnabled'] as bool? ?? true;
        final fullParkingLimit =
            settings['fullParkingLimit'] as String? ?? '10%';

        return StreamBuilder(
          stream: _db.collection('parking_locations').snapshots(),
          builder: (context, locSnap) {
            bool hasAlert = false;

            if (locSnap.hasData) {
              for (final doc in locSnap.data!.docs) {
                final data = doc.data();
                final capacity = _readNumber(data, 'capacity');
                final occupied = _readNumber(data, 'occupied');
                final available = (capacity - occupied).clamp(0, capacity);

                final isFull = capacity > 0 && available <= 0;
                final isAlmostFull =
                    !isFull &&
                    notificationsEnabled &&
                    _reachesParkingLimit(
                      capacity: capacity,
                      occupied: occupied,
                      available: available,
                      limitSetting: fullParkingLimit,
                    );

                if (isFull || isAlmostFull) {
                  hasAlert = true;
                  break;
                }
              }
            }

            return InkWell(
              onTap: _showParkingNotifications,
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  if (hasAlert)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF0F56D2),
                            width: 1.5,
                          ),
                        ),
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

  // Notifikasi dialog ketersediaan slot parkir
  void _showParkingNotifications() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return StreamBuilder(
          stream: _db.collection('app_settings').doc('parking').snapshots(),
          builder: (context, settingsSnap) {
            final settings = _readDocData(settingsSnap.data);
            final notificationsEnabled =
                settings['notificationsEnabled'] as bool? ?? true;
            final fullParkingLimit =
                settings['fullParkingLimit'] as String? ?? '10%';

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1258C7).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: Color(0xFF1258C7),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Informasi Parkir',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0C223E),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildNotificationItem(
                        'ICT',
                        'Parkiran ICT',
                        notificationsEnabled: notificationsEnabled,
                        fullParkingLimit: fullParkingLimit,
                      ),
                      const SizedBox(height: 12),
                      _buildNotificationItem(
                        'PU',
                        'Parkiran PU',
                        notificationsEnabled: notificationsEnabled,
                        fullParkingLimit: fullParkingLimit,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    'Tutup',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1258C7),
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

  Widget _buildNotificationItem(
    String locationCode,
    String fallbackName, {
    required bool notificationsEnabled,
    required String fullParkingLimit,
  }) {
    return StreamBuilder(
      stream: _watchLocation(locationCode),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = _readDocData(snapshot.data);
        final name = data['name'] as String? ?? fallbackName;
        final capacity = _readNumber(data, 'capacity');
        final occupied = _readNumber(data, 'occupied');
        final available = (capacity - occupied).clamp(0, capacity);

        final bool isFull = available <= 0;
        final bool isAlmostFull =
            !isFull &&
            notificationsEnabled &&
            _reachesParkingLimit(
              capacity: capacity,
              occupied: occupied,
              available: available,
              limitSetting: fullParkingLimit,
            );

        final statusColor = isFull
            ? const Color(0xFFEF4444)
            : isAlmostFull
            ? const Color(0xFFF59E0B)
            : const Color(0xFF10B981);

        final statusText = isFull
            ? 'PENUH'
            : isAlmostFull
            ? 'HAMPIR PENUH'
            : 'TERSEDIA';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: statusColor.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: const Color(0xFF0C223E),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$available slot tersedia dari $capacity kapasitas.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFF536780),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                statusText,
                style: GoogleFonts.plusJakartaSans(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Format tanggal riwayat
  String _formatDateTimeRange(dynamic entryTime, dynamic exitTime) {
    if (entryTime is! Timestamp) return 'Waktu tidak tersedia';

    final entryDate = entryTime.toDate();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Ags',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    final dateStr =
        '${entryDate.day} ${months[entryDate.month - 1]} ${entryDate.year}';
    final entryHour = entryDate.hour.toString().padLeft(2, '0');
    final entryMinute = entryDate.minute.toString().padLeft(2, '0');
    final entryTimeStr = '$entryHour:$entryMinute';

    if (exitTime is Timestamp) {
      final exitDate = exitTime.toDate();
      final exitHour = exitDate.hour.toString().padLeft(2, '0');
      final exitMinute = exitDate.minute.toString().padLeft(2, '0');
      return '$dateStr • $entryTimeStr - $exitHour:$exitMinute';
    }

    return '$dateStr • $entryTimeStr - Sekarang';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeScreen(),
          const ClientHistoryPage(),
          const ClientProfilePage(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0C223E).withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavTab(
                  index: 0,
                  label: 'Beranda',
                  icon: Icons.home_rounded,
                  activeIcon: Icons.home_rounded,
                ),
                _buildNavTab(
                  index: 1,
                  label: 'Riwayat',
                  icon: Icons.access_time_rounded,
                  activeIcon: Icons.access_time_filled_rounded,
                ),
                _buildNavTab(
                  index: 2,
                  label: 'Profil',
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavTab({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final bool isSelected = _selectedIndex == index;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedIndex = index;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected
                  ? const Color(0xFF1258C7)
                  : const Color(0xFF94A3B8),
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? const Color(0xFF1258C7)
                    : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── BERANDA DASHBOARD USER ──
  Widget _buildHomeScreen() {
    final user = _auth.currentUser;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. HEADER BIRU MELENGKUNG DENGAN KARTU TUMPANG TINDIH ──
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Latar Belakang Biru Melengkung
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F56D2),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF0C48BC), Color(0xFF1258C7)],
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(28),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 115),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Sapaan user + tombol notifikasi sejajar.
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: user != null
                                  ? StreamBuilder(
                                      stream: _db
                                          .collection('users')
                                          .doc(user.uid)
                                          .snapshots(),
                                      builder: (context, snapshot) {
                                        String displayName = 'Pengguna';
                                        if (snapshot.hasData &&
                                            snapshot.data!.exists) {
                                          final data = _readDocData(
                                            snapshot.data,
                                          );
                                          final fullName =
                                              (data['name'] as String? ?? '')
                                                  .trim();
                                          if (fullName.isNotEmpty) {
                                            displayName = fullName
                                                .split(' ')
                                                .first;
                                          }
                                        } else if (user.displayName != null &&
                                            user.displayName!.isNotEmpty) {
                                          displayName = user.displayName!
                                              .split(' ')
                                              .first;
                                        }

                                        return Text(
                                          'Halo, $displayName! 👋',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            letterSpacing: 0.2,
                                          ),
                                        );
                                      },
                                    )
                                  : Text(
                                      'Halo, Pengguna! 👋',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            _buildNotificationBellButton(),
                          ],
                        ),

                        const SizedBox(height: 6),
                        Text(
                          'Selamat datang di ParkSpot. Cek\nketersediaan parkir.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.88),
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),
              ),

              // ── 2. DUA KARTU PARKIRAN (ICT & PU) MENUMPUK DI HEADER ──
              Positioned(
                left: 18,
                right: 18,
                bottom: -55,
                child: Row(
                  children: [
                    Expanded(
                      child: _buildRealtimeParkingCard(
                        locationCode: 'ICT',
                        fallbackName: 'Parkiran ICT',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildRealtimeParkingCard(
                        locationCode: 'PU',
                        fallbackName: 'Parkiran PU',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Jarak penyeimbang karena kartu menonjol keluar stack
          const SizedBox(height: 76),

          // ── 3. AREA KONTEN BAWAH ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── TOMBOL UTAMA: SCAN QR PARKIR ──
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ClientScanQRPage(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1258C7),
                    foregroundColor: Colors.white,
                    elevation: 3,
                    shadowColor: const Color(
                      0xFF1258C7,
                    ).withValues(alpha: 0.35),
                    minimumSize: const Size(double.infinity, 54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.qr_code_scanner_rounded, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        'Scan QR Parkir',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'Pindai QR untuk otomatis masuk/keluar',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ),
                const SizedBox(height: 26),

                // ── HEADER SECTION: RIWAYAT PARKIR ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Riwayat Parkir',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0C223E),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _selectedIndex = 1; // Pindah ke tab Riwayat
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Lihat semua',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1258C7),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Color(0xFF1258C7),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // ── CUPLIKAN ITEM RIWAYAT TERAKHIR ──
                _buildRecentHistoryList(),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── WIDGET KARTU REAL-TIME UNTUK ICT / PU ──
  Widget _buildRealtimeParkingCard({
    required String locationCode,
    required String fallbackName,
  }) {
    return StreamBuilder(
      stream: _db.collection('app_settings').doc('parking').snapshots(),
      builder: (context, settingsSnap) {
        final settings = _readDocData(settingsSnap.data);
        final fullParkingLimit =
            settings['fullParkingLimit'] as String? ?? '10%';

        return StreamBuilder(
          stream: _watchLocation(locationCode),
          builder: (context, snapshot) {
            int capacity = 100;
            int occupied = 0;
            String name = fallbackName;

            if (snapshot.hasData && snapshot.data!.exists) {
              final data = _readDocData(snapshot.data);
              name = data['name'] as String? ?? fallbackName;
              capacity = _readNumber(data, 'capacity');
              occupied = _readNumber(data, 'occupied');
            }

            final safeCapacity = capacity > 0 ? capacity : 1;
            final safeOccupied = occupied.clamp(0, safeCapacity);
            final available = safeCapacity - safeOccupied;
            final double ratio = available / safeCapacity;

            final bool isFull = available <= 0;
            final bool isAlmostFull =
                !isFull &&
                _reachesParkingLimit(
                  capacity: safeCapacity,
                  occupied: safeOccupied,
                  available: available,
                  limitSetting: fullParkingLimit,
                );

            final badgeColor = isFull
                ? const Color(0xFFEF4444)
                : isAlmostFull
                ? const Color(0xFFF59E0B)
                : const Color(0xFF10B981);

            final badgeText = isFull
                ? 'Penuh'
                : isAlmostFull
                ? 'Hampir Penuh'
                : 'Tersedia';

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EDF6)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0C223E).withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Kartu: Ikon Gedung + Nama Lokasi
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF1258C7,
                          ).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.apartment_rounded,
                          size: 16,
                          color: Color(0xFF1258C7),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0C223E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Angka Rasio Slot Besar: 95 / 100
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '$available',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0C223E),
                          ),
                        ),
                        TextSpan(
                          text: ' / $safeCapacity',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF0C223E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // LinearProgressIndicator
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio.clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Badge Status (Tersedia / Hampir Penuh / Penuh)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeText,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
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

  // ── CUPLIKAN RIWAYAT PARKIR TERBARU ──
  Widget _buildRecentHistoryList() {
    final user = _auth.currentUser;
    if (user == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder(
      stream: _db
          .collection('parking_transactions')
          .where('userId', isEqualTo: user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5EDF6)),
            ),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5EDF6)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1258C7).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.history_rounded,
                    color: Color(0xFF1258C7),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Belum Ada Riwayat Parkir',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0C223E),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Aktivitas parkirmu akan tercatat otomatis di sini.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Urutkan transaksi terbaru
        final sortedDocs = List.of(docs);
        sortedDocs.sort((a, b) {
          final aTime = a.data()['entryTime'];
          final bTime = b.data()['entryTime'];
          final aDate = aTime is Timestamp ? aTime.toDate() : DateTime(1970);
          final bDate = bTime is Timestamp ? bTime.toDate() : DateTime(1970);
          return bDate.compareTo(aDate);
        });

        // Ambil 1–2 item teratas
        final recentDocs = sortedDocs.take(2).toList();

        return Column(
          children: recentDocs.map((doc) {
            final data = doc.data();
            final locationCode = data['locationCode'] as String? ?? 'ICT';
            final locationName = 'Parkiran $locationCode';
            final entryTime = data['entryTime'];
            final exitTime = data['exitTime'];
            final timeRangeStr = _formatDateTimeRange(entryTime, exitTime);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5EDF6)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0C223E).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _selectedIndex = 1; // Pindah ke tab riwayat lengkap
                  });
                },
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF4FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.two_wheeler_rounded,
                        color: Color(0xFF1258C7),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            locationName,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0C223E),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            timeRangeStr,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF9CA3AF),
                      size: 20,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
