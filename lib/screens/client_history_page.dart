import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/soft_ui.dart';

class ClientHistoryPage extends StatefulWidget {
  const ClientHistoryPage({super.key});

  @override
  State<ClientHistoryPage> createState() => _ClientHistoryPageState();
}

class _ClientHistoryPageState extends State<ClientHistoryPage> {
  static const String _allLocations = 'Semua';
  static const List<String> _locationFilters = ['Semua', 'ICT', 'PU'];
  static const List<String> _monthNames = [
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

  static const Color _activeGreen = Color(0xFF0E9F6E);
  static const Color _activeGreenBackground = Color(0xFFE8F8F1);
  static const Color _neutralBadgeBackground = Color(0xFFF1F5F9);
  static const Color _neutralBadgeText = Color(0xFF64748B);

  String _selectedLocation = _allLocations;

  User? _user;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _historyStream;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();

    _user = FirebaseAuth.instance.currentUser;

    final user = _user;
    if (user != null) {
      _historyStream = FirebaseFirestore.instance
          .collection('parking_transactions')
          .where('userId', isEqualTo: user.uid)
          .snapshots();
    }

    // Durasi parkir aktif dihitung ulang setiap 30 detik.
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  String _formatDate(dynamic value) {
    if (value is! Timestamp) return '-';

    final date = value.toDate();
    return '${date.day} ${_monthNames[date.month - 1]} ${date.year}';
  }

  String _formatTime(dynamic value) {
    if (value is! Timestamp) return '-';

    final date = value.toDate();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  Duration _parkingDuration(dynamic entryTime, dynamic exitTime) {
    if (entryTime is! Timestamp) return Duration.zero;

    final start = entryTime.toDate();
    final end = exitTime is Timestamp ? exitTime.toDate() : DateTime.now();
    final difference = end.difference(start);

    return difference.isNegative ? Duration.zero : difference;
  }

  String _formatDuration(Duration duration) {
    final totalMinutes = duration.inMinutes;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    if (hours <= 0) return '${minutes}m';
    if (minutes == 0) return '${hours}j';

    return '${hours}j ${minutes}m';
  }

  bool _isActive(Map<String, dynamic> item) {
    final rawStatus = (item['status'] as String? ?? 'active').toLowerCase();
    final isAutoReset = rawStatus == 'auto_reset';
    final exitTime = item['exitTime'];

    return !isAutoReset && (rawStatus == 'active' || exitTime == null);
  }

  String _locationName(String locationCode) {
    if (locationCode == 'ICT') return 'Parkiran ICT';
    if (locationCode == 'PU') return 'Parkiran PU';

    return 'Parkiran $locationCode';
  }

  String _plateNumber(Map<String, dynamic> item) {
    final rawPlate =
        item['vehiclePlate'] ?? item['plateNumber'] ?? item['plate'] ?? '-';

    return rawPlate.toString().trim().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null || _historyStream == null) {
      return const Center(
        child: Text('Silakan login untuk melihat riwayat parkir.'),
      );
    }

    return ColoredBox(
      color: AppTheme.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Riwayat Parkir',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.darkBlue,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Lihat catatan kendaraan masuk dan keluar.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(child: _buildLocationFilters()),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _historyStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _buildErrorState();
                  }

                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                    );
                  }

                  final documents =
                      List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                        snapshot.data?.docs ?? const [],
                      );

                  documents.sort((a, b) {
                    final aTime = a.data()['entryTime'];
                    final bTime = b.data()['entryTime'];

                    final aDate = aTime is Timestamp
                        ? aTime.toDate()
                        : DateTime.fromMillisecondsSinceEpoch(0);

                    final bDate = bTime is Timestamp
                        ? bTime.toDate()
                        : DateTime.fromMillisecondsSinceEpoch(0);

                    return bDate.compareTo(aDate);
                  });

                  final filteredDocuments = _selectedLocation == _allLocations
                      ? documents
                      : documents.where((document) {
                          final locationCode =
                              (document.data()['locationCode'] ?? '')
                                  .toString()
                                  .toUpperCase();

                          return locationCode == _selectedLocation;
                        }).toList();

                  if (filteredDocuments.isEmpty) {
                    return _buildEmptyState(documents.isEmpty);
                  }

                  return ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: filteredDocuments.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final document = filteredDocuments[index];

                      return FadeSlideIn(
                        key: ValueKey('history-${document.id}'),
                        delay: Duration(
                          milliseconds: 50 + (index > 5 ? 5 : index) * 40,
                        ),
                        child: _buildHistoryCard(document),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationFilters() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: _locationFilters.map((location) {
        final isSelected = _selectedLocation == location;

        return PressableScale(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_selectedLocation == location) return;

              setState(() {
                _selectedLocation = location;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.primaryStrong : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected ? AppTheme.primaryStrong : AppTheme.border,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.primaryStrong.withValues(alpha: 0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                location,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : AppTheme.darkBlue,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHistoryCard(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final item = document.data();
    final locationCode = (item['locationCode'] ?? '-').toString().toUpperCase();
    final entryTime = item['entryTime'];
    final exitTime = item['exitTime'];
    final isActive = _isActive(item);
    final duration = _parkingDuration(entryTime, exitTime);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkBlue.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.softBlue,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Text(
                  'P',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryBlue,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _locationName(locationCode),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatDate(entryTime)} • '
                      'Durasi: ${_formatDuration(duration)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(isActive),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: AppTheme.border),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.two_wheeler_rounded,
                size: 18,
                color: AppTheme.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _plateNumber(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.darkBlue,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _HistoryTime(
                  label: 'Waktu Masuk',
                  value: _formatTime(entryTime),
                  icon: Icons.login_rounded,
                  valueColor: AppTheme.primaryBlue,
                ),
              ),
              Container(
                width: 1,
                height: 38,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: AppTheme.border,
              ),
              Expanded(
                child: _HistoryTime(
                  label: 'Waktu Keluar',
                  value: isActive ? 'Sedang Parkir' : _formatTime(exitTime),
                  icon: Icons.logout_rounded,
                  valueColor: isActive ? AppTheme.muted : _activeGreen,
                  valueFontSize: isActive ? 13.5 : 17,
                  isPlaceholder: isActive,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(bool isActive) {
    final background = isActive
        ? _activeGreenBackground
        : _neutralBadgeBackground;
    final foreground = isActive ? _activeGreen : _neutralBadgeText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isActive ? 'Aktif' : 'Selesai',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool noDataAtAll) {
    final title = noDataAtAll
        ? 'Belum ada riwayat parkir'
        : 'Tidak ada riwayat di Parkiran $_selectedLocation';

    final subtitle = noDataAtAll
        ? 'Aktivitas parkir kamu akan muncul di sini setelah tercatat.'
        : 'Coba pilih lokasi lain atau lihat semua riwayat.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppTheme.softBlue,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.history_rounded,
                  color: AppTheme.primaryBlue,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.darkBlue,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.slotOccupied.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  color: AppTheme.slotOccupied,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Riwayat belum dapat dimuat',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.darkBlue,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Periksa koneksi internet dan Firestore Rules, '
                'lalu coba lagi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryTime extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color valueColor;
  final double valueFontSize;
  final bool isPlaceholder;

  const _HistoryTime({
    required this.label,
    required this.value,
    required this.icon,
    required this.valueColor,
    this.valueFontSize = 17,
    this.isPlaceholder = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: AppTheme.muted),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppTheme.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: valueFontSize,
            fontWeight: isPlaceholder ? FontWeight.w600 : FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
