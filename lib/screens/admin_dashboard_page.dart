import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/soft_ui.dart';
import 'admin_monitoring_page.dart';
import 'admin_history_page.dart';
import 'admin_settings_page.dart';
import 'admin_vehicles_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  int _selectedIndex = 0;

  Map _readDocData(DocumentSnapshot? doc) {
    final raw = doc?.data();
    if (raw is Map) return raw;
    return const {};
  }

  // =====================================
  // NAVIGASI UTAMA
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
      body: AnimatedIndexedStack(
        index: _selectedIndex,
        children: [
          _buildDashboard(),
          const SafeArea(bottom: false, child: AdminHistoryPage()),
          const SafeArea(bottom: false, child: AdminVehiclesPage()),
          const SafeArea(bottom: false, child: AdminSettingsPage()),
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
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: [
                _buildNavTab(
                  index: 0,
                  label: 'Dashboard',
                  icon: Icons.grid_view_rounded,
                  activeIcon: Icons.grid_view_rounded,
                ),
                _buildNavTab(
                  index: 1,
                  label: 'Riwayat',
                  icon: Icons.history_rounded,
                  activeIcon: Icons.history_rounded,
                ),
                _buildNavTab(
                  index: 2,
                  label: 'Kendaraan',
                  icon: Icons.two_wheeler_rounded,
                  activeIcon: Icons.two_wheeler_rounded,
                ),
                _buildNavTab(
                  index: 3,
                  label: 'Pengaturan',
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings_rounded,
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

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedIndex = index;
          });
        },
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                color: isSelected
                    ? const Color(0xFF1258C7)
                    : const Color(0xFF94A3B8),
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? const Color(0xFF1258C7)
                      : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // 1. DASHBOARD ADMIN REAL-TIME
  // =====================================

  Widget _buildDashboard() {
    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection('parking_locations')
          .snapshots(),
      builder: (context, locationSnapshot) {
        if (locationSnapshot.connectionState == ConnectionState.waiting) {
          return _loadingView();
        }

        if (locationSnapshot.hasError) {
          return _errorView(
            'Gagal mengambil data lokasi parkir.',
            locationSnapshot.error,
          );
        }

        final locations = {
          for (final doc in locationSnapshot.data?.docs ?? [])
            doc.id: doc.data(),
        };

        final ictData = locations['ICT'];
        final puData = locations['PU'];

        final ictCapacity = _readInt(ictData?['capacity']);
        final ictOccupied = _readInt(ictData?['occupied']);
        final puCapacity = _readInt(puData?['capacity']);
        final puOccupied = _readInt(puData?['occupied']);

        return StreamBuilder(
          stream: FirebaseFirestore.instance
              .collection('parking_transactions')
              .snapshots(),
          builder: (context, transactionSnapshot) {
            if (transactionSnapshot.connectionState ==
                ConnectionState.waiting) {
              return _loadingView();
            }

            if (transactionSnapshot.hasError) {
              return _errorView(
                'Gagal mengambil data transaksi parkir.',
                transactionSnapshot.error,
              );
            }

            final transactions = transactionSnapshot.data?.docs ?? [];
            final recentActivities = <_RecentActivityItem>[];

            for (final doc in transactions) {
              final data = doc.data();
              final entryTime = data['entryTime'];
              final exitTime = data['exitTime'];

              final bool isExit = exitTime is Timestamp;
              final DateTime? eventTime = isExit
                  ? exitTime.toDate()
                  : (entryTime is Timestamp ? entryTime.toDate() : null);

              if (eventTime == null) continue;

              final rawPlate =
                  (data['vehiclePlate'] ??
                          data['plateNumber'] ??
                          data['plate'] ??
                          '-')
                      .toString()
                      .trim()
                      .toUpperCase();
              final locationCode = (data['locationCode'] ?? '-')
                  .toString()
                  .trim()
                  .toUpperCase();

              recentActivities.add(
                _RecentActivityItem(
                  plate: rawPlate,
                  actionLabel: isExit ? 'Keluar' : 'Masuk',
                  locationCode: locationCode,
                  eventTime: eventTime,
                ),
              );
            }

            recentActivities.sort((a, b) => b.eventTime.compareTo(a.eventTime));
            final latestActivities = recentActivities.take(3).toList();

            return StreamBuilder(
              stream: FirebaseFirestore.instance
                  .collection('app_settings')
                  .doc('parking')
                  .snapshots(),
              builder: (context, settingsSnapshot) {
                if (settingsSnapshot.hasError) {
                  return _errorView(
                    'Gagal membaca pengaturan aplikasi.',
                    settingsSnapshot.error,
                  );
                }

                final settings = _readDocData(settingsSnapshot.data);
                final notificationsEnabled =
                    settings['notificationsEnabled'] as bool? ?? true;
                final fullParkingLimit =
                    settings['fullParkingLimit'] as String? ?? '10%';

                return _buildDashboardContent(
                  ictCapacity: ictCapacity,
                  ictOccupied: ictOccupied,
                  puCapacity: puCapacity,
                  puOccupied: puOccupied,
                  ictExists: ictData != null,
                  puExists: puData != null,
                  recentActivities: latestActivities,
                  notificationsEnabled: notificationsEnabled,
                  fullParkingLimit: fullParkingLimit,
                );
              },
            );
          },
        );
      },
    );
  }

  bool _reachesLimit({
    required int capacity,
    required int occupied,
    required int available,
    required String fullParkingLimit,
  }) {
    if (capacity <= 0) return false;
    if (fullParkingLimit == '5 slot') return available <= 5;
    if (fullParkingLimit == '5%') return occupied / capacity >= 0.95;
    return occupied / capacity >= 0.90;
  }

  // =====================================
  // ISI DASHBOARD
  // =====================================

  Widget _buildDashboardContent({
    required int ictCapacity,
    required int ictOccupied,
    required int puCapacity,
    required int puOccupied,
    required bool ictExists,
    required bool puExists,
    required List<_RecentActivityItem> recentActivities,
    required bool notificationsEnabled,
    required String fullParkingLimit,
  }) {
    final ictAvailable = _available(ictCapacity, ictOccupied);
    final puAvailable = _available(puCapacity, puOccupied);

    final totalCapacity = ictCapacity + puCapacity;
    final totalOccupied = ictOccupied + puOccupied;
    final totalAvailable = ictAvailable + puAvailable;

    final isIctAlmostFull =
        notificationsEnabled &&
        _reachesLimit(
          capacity: ictCapacity,
          occupied: ictOccupied,
          available: ictAvailable,
          fullParkingLimit: fullParkingLimit,
        );

    final isPuAlmostFull =
        notificationsEnabled &&
        _reachesLimit(
          capacity: puCapacity,
          occupied: puOccupied,
          available: puAvailable,
          fullParkingLimit: fullParkingLimit,
        );

    return RefreshIndicator(
      onRefresh: () async {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. HEADER BIRU MELENGKUNG + KARTU RINGKASAN 3 KOLOM ──
            Stack(
              clipBehavior: Clip.none,
              children: [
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
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 102),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Halo, Admin! 👋',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Pantau ketersediaan dan aktivitas parkir kampus.',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.90),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Kartu Ringkasan 3 Kolom Sejajar
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: -58,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE8EEF8)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFF0C223E,
                          ).withValues(alpha: 0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _SummaryColumnItem(
                              label: 'Total Slot',
                              value: totalCapacity,
                              color: const Color(0xFF1258C7),
                              background: const Color(0xFFEAF2FF),
                              badgeChild: Text(
                                'P',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1258C7),
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            indent: 8,
                            endIndent: 8,
                            color: Color(0xFFE8EEF8),
                          ),
                          Expanded(
                            child: _SummaryColumnItem(
                              label: 'Terisi',
                              value: totalOccupied,
                              color: const Color(0xFFDB6B32),
                              background: const Color(0xFFFFF0E7),
                              badgeChild: const Icon(
                                Icons.two_wheeler_rounded,
                                color: Color(0xFFDB6B32),
                                size: 20,
                              ),
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            indent: 8,
                            endIndent: 8,
                            color: Color(0xFFE8EEF8),
                          ),
                          Expanded(
                            child: _SummaryColumnItem(
                              label: 'Tersedia',
                              value: totalAvailable,
                              color: const Color(0xFF21966D),
                              background: const Color(0xFFE6F7EF),
                              badgeChild: const Icon(
                                Icons.check_circle_outline_rounded,
                                color: Color(0xFF21966D),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 76),

            // ── KONTEN UTAMA DASHBOARD ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isIctAlmostFull) ...[
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 60),
                      child: _buildAlmostFullAlert(
                        locationCode: 'ICT',
                        locationName: 'Parkiran ICT',
                        occupied: ictOccupied,
                        capacity: ictCapacity,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (isPuAlmostFull) ...[
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 90),
                      child: _buildAlmostFullAlert(
                        locationCode: 'PU',
                        locationName: 'Parkiran PU',
                        occupied: puOccupied,
                        capacity: puCapacity,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (isIctAlmostFull || isPuAlmostFull)
                    const SizedBox(height: 6),

                  // ── 2. AKSES CEPAT (3 TOMBOL PINTASAN) ──
                  Text(
                    'Akses Cepat',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF0C223E),
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _QuickActionPill(
                          icon: Icons.badge_outlined,
                          label: 'Cek STNK',
                          onTap: () => setState(() => _selectedIndex = 2),
                        ),
                        const SizedBox(width: 8),
                        _QuickActionPill(
                          icon: Icons.qr_code_2_rounded,
                          label: 'Kelola QR',
                          onTap: () => setState(() => _selectedIndex = 3),
                        ),
                        const SizedBox(width: 8),
                        _QuickActionPill(
                          icon: Icons.tune_rounded,
                          label: 'Atur Kapasitas',
                          onTap: () => setState(() => _selectedIndex = 3),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── 3. KONDISI PARKIR (2 KOLOM BERDAMPINGAN) ──
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Kondisi Parkir',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF0C223E),
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminMonitoringPage(
                              initialLocation: 'ICT',
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Lihat Detail',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF1258C7),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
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
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AdminMonitoringPage(
                                initialLocation: 'ICT',
                              ),
                            ),
                          ),
                          child: _CompactParkingLocationCard(
                            name: 'Parkiran ICT',
                            capacity: ictCapacity,
                            occupied: ictOccupied,
                            exists: ictExists,
                            fullParkingLimit: fullParkingLimit,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AdminMonitoringPage(
                                initialLocation: 'PU',
                              ),
                            ),
                          ),
                          child: _CompactParkingLocationCard(
                            name: 'Parkiran PU',
                            capacity: puCapacity,
                            occupied: puOccupied,
                            exists: puExists,
                            fullParkingLimit: fullParkingLimit,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ── 4. AKTIVITAS TERBARU (3 TRANSAKSI TERAKHIR) ──
                  Text(
                    'Aktivitas Terbaru',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF0C223E),
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),

                  _buildRecentActivitiesCard(recentActivities),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivitiesCard(List<_RecentActivityItem> items) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEF8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0C223E).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: items.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEAF2FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.two_wheeler_rounded,
                      color: Color(0xFF1258C7),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Belum ada aktivitas parkir.',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF64748B),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEAF2FF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.two_wheeler_rounded,
                            color: Color(0xFF1258C7),
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${items[i].plate} — ${items[i].actionLabel} ${items[i].locationCode}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF0C223E),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatRelativeTime(items[i].eventTime),
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF64748B),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < items.length - 1)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 14,
                      endIndent: 14,
                      color: Color(0xFFF1F5F9),
                    ),
                ],
              ],
            ),
    );
  }

  String _formatRelativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.isNegative || diff.inSeconds < 60) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';

    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '${time.day}/${time.month} $hour:$minute';
  }

  // =====================================
  // PERINGATAN PARKIRAN PENUH / HAMPIR PENUH
  // =====================================

  Widget _buildAlmostFullAlert({
    required String locationCode,
    required String locationName,
    required int occupied,
    required int capacity,
  }) {
    final available = (capacity - occupied).clamp(0, capacity).toInt();
    final isFull = available <= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isFull ? const Color(0xFFFEF2F2) : const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFull ? const Color(0xFFFECACA) : const Color(0xFFFFDCA8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isFull
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFFFE3B5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: isFull
                      ? const Color(0xFFDC2626)
                      : const Color(0xFFB66A00),
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isFull
                      ? '$locationName Penuh!'
                      : '$locationName Hampir Penuh!',
                  style: TextStyle(
                    color: isFull
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF805000),
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isFull
                ? 'Kapasitas parkir telah terisi 100%. Tidak ada slot parkir tersisa.'
                : 'Kapasitas parkir telah terisi '
                      '${(occupied / capacity * 100).round()}%. '
                      'Tersisa $available slot parkir.',
            style: TextStyle(
              color: isFull ? const Color(0xFF991B1B) : const Color(0xFF805000),
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        AdminMonitoringPage(initialLocation: locationCode),
                  ),
                );
              },
              icon: const Icon(Icons.visibility_outlined, size: 17),
              label: const Text('Lihat Monitoring'),
              style: TextButton.styleFrom(
                foregroundColor: isFull
                    ? const Color(0xFFDC2626)
                    : const Color(0xFFB66A00),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // LOADING DAN ERROR
  // =====================================

  Widget _loadingView() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        SizedBox(height: 24),
        SoftShimmer(
          height: 150,
          borderRadius: BorderRadius.all(Radius.circular(22)),
        ),
        SizedBox(height: 20),
        SoftShimmer(
          height: 110,
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: SoftShimmer(
                height: 135,
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: SoftShimmer(
                height: 135,
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _errorView(String message, Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 45,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.darkBlue,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error?.toString() ?? 'Kesalahan tidak diketahui.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // MEMBACA ANGKA DARI FIRESTORE
  // =====================================

  int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  int _available(int capacity, int occupied) {
    return (capacity - occupied).clamp(0, capacity).toInt();
  }
}

// =====================================
// KOLOM RINGKASAN DI DALAM 1 KARTU
// =====================================

class _SummaryColumnItem extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final Color background;
  final Widget badgeChild;

  const _SummaryColumnItem({
    required this.label,
    required this.value,
    required this.color,
    required this.background,
    required this.badgeChild,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: badgeChild,
        ),
        const SizedBox(height: 10),
        AnimatedCounter(
          value: value,
          style: GoogleFonts.plusJakartaSans(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 22,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF64748B),
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// =====================================
// KARTU KONDISI PARKIR KOMPAK (2 KOLOM)
// =====================================

class _CompactParkingLocationCard extends StatelessWidget {
  final String name;
  final int capacity;
  final int occupied;
  final bool exists;
  final String fullParkingLimit;

  const _CompactParkingLocationCard({
    required this.name,
    required this.capacity,
    required this.occupied,
    required this.exists,
    required this.fullParkingLimit,
  });

  @override
  Widget build(BuildContext context) {
    final available = capacity > 0
        ? (capacity - occupied).clamp(0, capacity).toInt()
        : 0;
    final ratio = capacity > 0 ? (occupied / capacity).clamp(0.0, 1.0) : 0.0;
    final remainingRatio = capacity > 0
        ? (available / capacity).clamp(0.0, 1.0)
        : 0.0;

    final bool isFull = capacity > 0 && available <= 0;
    final bool almostFull;
    if (capacity <= 0 || isFull) {
      almostFull = false;
    } else if (fullParkingLimit == '5 slot') {
      almostFull = available <= 5;
    } else if (fullParkingLimit == '5%') {
      almostFull = ratio >= 0.95;
    } else {
      almostFull = ratio >= 0.90;
    }

    final hasData = exists && capacity > 0;

    final statusColor = !hasData
        ? AppTheme.muted
        : isFull
        ? const Color(0xFFDC2626)
        : almostFull
        ? Colors.deepOrange
        : const Color(0xFF16A34A);

    final statusBackground = !hasData
        ? const Color(0xFFF1F5F9)
        : isFull
        ? const Color(0xFFFEE2E2)
        : almostFull
        ? const Color(0xFFFFF0E7)
        : const Color(0xFFE6F7EF);

    final statusText = !hasData
        ? 'Kosong'
        : isFull
        ? 'Penuh'
        : almostFull
        ? 'Hampir Penuh'
        : 'Normal';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEF8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0C223E).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF0C223E),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBackground,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusText,
                  style: GoogleFonts.plusJakartaSans(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                  text: ' / $capacity',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                'Terisi: $occupied slot',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: Color(0xFF94A3B8),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: hasData ? remainingRatio : 0,
              minHeight: 6,
              backgroundColor: const Color(0xFFE8EEF8),
              valueColor: AlwaysStoppedAnimation<Color>(
                isFull
                    ? const Color(0xFFDC2626)
                    : almostFull
                    ? Colors.deepOrange
                    : const Color(0xFF16A34A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================
// TOMBOL PINTASAN AKSES CEPAT
// =====================================

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFDCE6F5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: const Color(0xFF0C223E)),
              const SizedBox(width: 7),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF0C223E),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================
// MODEL ITEM AKTIVITAS TERBARU
// =====================================

class _RecentActivityItem {
  final String plate;
  final String actionLabel;
  final String locationCode;
  final DateTime eventTime;

  const _RecentActivityItem({
    required this.plate,
    required this.actionLabel,
    required this.locationCode,
    required this.eventTime,
  });
}
