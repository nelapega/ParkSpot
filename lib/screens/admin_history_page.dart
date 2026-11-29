import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

class AdminHistoryPage extends StatefulWidget {
  const AdminHistoryPage({super.key});

  @override
  State<AdminHistoryPage> createState() => _AdminHistoryPageState();
}

class _AdminHistoryPageState extends State<AdminHistoryPage> {
  static const List<String> _filters = ['Semua', 'Aktif', 'Selesai'];

  String _selectedFilter = 'Semua';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('parking_transactions')
          .orderBy('entryTime', descending: true)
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
                  const Icon(Icons.error_outline, color: Colors.red, size: 45),
                  const SizedBox(height: 12),
                  const Text(
                    'Gagal memuat riwayat parkir.',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Periksa koneksi internet dan izin akses Firebase.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 11),
                  ),
                ],
              ),
            ),
          );
        }

        final history = snapshot.data!.docs
            .map((document) => _ParkingHistory.fromMap(document.data()))
            .toList();

        final query = _searchQuery.trim().toUpperCase();
        final filteredHistory = history.where((item) {
          final matchesStatus =
              _selectedFilter == 'Semua' || item.status == _selectedFilter;
          final matchesPlate =
              query.isEmpty || item.plate.toUpperCase().contains(query);
          return matchesStatus && matchesPlate;
        }).toList();

        final activeCount = history
            .where((item) => item.status == 'Aktif')
            .length;
        final completedCount = history
            .where((item) => item.status == 'Selesai')
            .length;

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 1. HEADER BERSIH ──
              Text(
                'Riwayat Parkir',
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF0C223E),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 16),

              // ── KARTU RINGKASAN 3 KOLOM SEJAJAR ──
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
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
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _SummaryColumn(
                          label: 'Total',
                          count: history.length,
                          valueColor: const Color(0xFF1258C7),
                          background: const Color(0xFFEAF2FF),
                          badgeChild: const Icon(
                            Icons.receipt_long_rounded,
                            color: Color(0xFF1258C7),
                            size: 19,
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
                        child: _SummaryColumn(
                          label: 'Aktif',
                          count: activeCount,
                          valueColor: const Color(0xFF16A34A),
                          background: const Color(0xFFE6F7EF),
                          badgeChild: Text(
                            'P',
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF16A34A),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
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
                        child: _SummaryColumn(
                          label: 'Selesai',
                          count: completedCount,
                          valueColor: const Color(0xFF0C223E),
                          background: const Color(0xFFF1F5F9),
                          badgeChild: const Icon(
                            Icons.check_circle_outline_rounded,
                            color: Color(0xFF475569),
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ── 2. PENCARIAN NOMOR PLAT ──
              TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _searchQuery = value);
                },
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  color: const Color(0xFF0C223E),
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'Cari nomor plat...',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF94A3B8),
                    fontSize: 13.5,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xFF64748B),
                    size: 20,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFF64748B),
                            size: 18,
                          ),
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFF1258C7),
                      width: 1.3,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // ── FILTER STATUS RATA KIRI ──
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  for (int i = 0; i < _filters.length; i++) ...[
                    _buildFilterPill(_filters[i]),
                    if (i < _filters.length - 1) const SizedBox(width: 8),
                  ],
                ],
              ),

              const SizedBox(height: 16),

              // ── 3. DAFTAR TRANSAKSI PARKIR ──
              if (filteredHistory.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE8EEF8)),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 42,
                        color: Color(0xFFCBD5E1),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        history.isEmpty
                            ? 'Belum ada transaksi parkir.'
                            : 'Tidak ada transaksi yang cocok.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF64748B),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...filteredHistory.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _HistoryCard(item: item),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterPill(String label) {
    final isSelected = _selectedFilter == label;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_selectedFilter == label) return;
        setState(() => _selectedFilter = label);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1258C7) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF1258C7)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF0C223E),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// MODEL RIWAYAT PARKIR
// ==========================================

class _ParkingHistory {
  final String plate;
  final String location;
  final String entryDate;
  final String entryTime;
  final String exitTime;
  final String status;

  const _ParkingHistory({
    required this.plate,
    required this.location,
    required this.entryDate,
    required this.entryTime,
    required this.exitTime,
    required this.status,
  });

  factory _ParkingHistory.fromMap(Map<String, dynamic> data) {
    final locationCode = (data['locationCode'] ?? '').toString().toUpperCase();
    final rawStatus = (data['status'] ?? '').toString().toLowerCase();

    return _ParkingHistory(
      plate: (data['vehiclePlate'] ?? data['plateNumber'] ?? 'Plat tidak tersedia')
          .toString()
          .trim()
          .toUpperCase(),
      location: locationCode == 'ICT'
          ? 'Parkiran ICT'
          : locationCode == 'PU'
          ? 'Parkiran PU'
          : 'Lokasi tidak diketahui',
      entryDate: _formatDate(data['entryTime']),
      entryTime: _formatTime(data['entryTime']),
      exitTime: _formatTime(data['exitTime']),
      status: rawStatus == 'active'
          ? 'Aktif'
          : rawStatus == 'completed'
          ? 'Selesai'
          : rawStatus == 'auto_reset'
          ? 'Ditutup Otomatis'
          : 'Lainnya',
    );
  }
}

// ==========================================
// FORMAT TANGGAL DAN WAKTU
// ==========================================

const List<String> _monthNames = [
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

String _formatDate(dynamic value) {
  final date = _toDateTime(value);
  if (date == null) return '-';
  return '${date.day} ${_monthNames[date.month - 1]} ${date.year}';
}

String _formatTime(dynamic value) {
  final date = _toDateTime(value);
  if (date == null) return '-';
  return '${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';
}

DateTime? _toDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate().toLocal();
  if (value is DateTime) return value.toLocal();
  return null;
}

String _twoDigits(int number) => number.toString().padLeft(2, '0');

// ==========================================
// KOLOM RINGKASAN DI DALAM 1 KARTU
// ==========================================

class _SummaryColumn extends StatelessWidget {
  final String label;
  final int count;
  final Color valueColor;
  final Color background;
  final Widget badgeChild;

  const _SummaryColumn({
    required this.label,
    required this.count,
    required this.valueColor,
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
          '$count',
          style: GoogleFonts.plusJakartaSans(
            color: valueColor,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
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

// ==========================================
// KARTU DETAIL TRANSAKSI
// ==========================================

class _HistoryCard extends StatelessWidget {
  final _ParkingHistory item;

  const _HistoryCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final isActive = item.status == 'Aktif';
    final isAutoReset = item.status == 'Ditutup Otomatis';

    final Color badgeBg;
    final Color badgeFg;

    if (isActive) {
      badgeBg = const Color(0xFFE6F7EF);
      badgeFg = const Color(0xFF16A34A);
    } else if (isAutoReset) {
      badgeBg = const Color(0xFFEAF2FF);
      badgeFg = const Color(0xFF1258C7);
    } else {
      badgeBg = const Color(0xFFF1F5F9);
      badgeFg = const Color(0xFF64748B);
    }

    return Container(
      padding: const EdgeInsets.all(16),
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
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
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
                      item.plate,
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF0C223E),
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.location} • ${item.entryDate}',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF64748B),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  item.status,
                  style: GoogleFonts.plusJakartaSans(
                    color: badgeFg,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _TimeInfo(
                  label: 'Waktu Masuk',
                  time: item.entryTime,
                  icon: Icons.login_rounded,
                  valueColor: const Color(0xFF1258C7),
                ),
              ),
              Expanded(
                child: _TimeInfo(
                  label: 'Waktu Keluar',
                  time: isActive ? 'Sedang Parkir' : item.exitTime,
                  icon: Icons.logout_rounded,
                  valueColor: isActive
                      ? const Color(0xFF64748B)
                      : const Color(0xFF16A34A),
                  isPlaceholder: isActive,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ==========================================
// INFORMASI WAKTU
// ==========================================

class _TimeInfo extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;
  final Color valueColor;
  final bool isPlaceholder;

  const _TimeInfo({
    required this.label,
    required this.time,
    required this.icon,
    required this.valueColor,
    this.isPlaceholder = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFF64748B), size: 15),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF64748B),
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          time,
          style: GoogleFonts.plusJakartaSans(
            color: valueColor,
            fontSize: isPlaceholder ? 13.5 : 15,
            fontWeight: isPlaceholder ? FontWeight.w600 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
