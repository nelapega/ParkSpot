import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:file_saver/file_saver.dart';

import 'admin_capacity_settings.dart';
import '../theme/app_theme.dart';

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key});

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  bool _notificationsEnabled = true;
  bool _autoResetEnabled = true;

  String _fullParkingLimit = '10%';

  bool _settingsLoading = true;
  String? _settingsError;

  final DocumentReference<Map<String, dynamic>> _settingsRef = FirebaseFirestore
      .instance
      .collection('app_settings')
      .doc('parking');

  // ==========================================
  // DAFTAR QR CODE PARKSPOT
  // ==========================================

  final List<_QrCodeItem> _qrCodes = const [
    _QrCodeItem(
      title: 'ICT Masuk',
      location: 'Parkiran ICT',
      data: 'PARKSPOT|ICT|MASUK',
      fileName: 'QR_ParkSpot_ICT_Masuk',
    ),
    _QrCodeItem(
      title: 'ICT Keluar',
      location: 'Parkiran ICT',
      data: 'PARKSPOT|ICT|KELUAR',
      fileName: 'QR_ParkSpot_ICT_Keluar',
    ),
    _QrCodeItem(
      title: 'PU Masuk',
      location: 'Parkiran PU',
      data: 'PARKSPOT|PU|MASUK',
      fileName: 'QR_ParkSpot_PU_Masuk',
    ),
    _QrCodeItem(
      title: 'PU Keluar',
      location: 'Parkiran PU',
      data: 'PARKSPOT|PU|KELUAR',
      fileName: 'QR_ParkSpot_PU_Keluar',
    ),
  ];

  // ==========================================
  // MEMUAT PENGATURAN FIREBASE
  // ==========================================

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final snapshot = await _settingsRef.get();

      if (!snapshot.exists) {
        await _settingsRef.set({
          'notificationsEnabled': true,
          'autoResetEnabled': true,
          'fullParkingLimit': '10%',
        });
      }

      final refreshedSnapshot =
          snapshot.exists ? snapshot : await _settingsRef.get();

      final data = refreshedSnapshot.data() ?? {};

      if (!mounted) return;

      setState(() {
        _notificationsEnabled = data['notificationsEnabled'] as bool? ?? true;
        _autoResetEnabled = data['autoResetEnabled'] as bool? ?? true;
        _fullParkingLimit = data['fullParkingLimit'] as String? ?? '10%';
        _settingsError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _settingsError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _settingsLoading = false;
        });
      }
    }
  }

  // ==========================================
  // MENYIMPAN PENGATURAN FIREBASE
  // ==========================================

  Future<void> _saveSetting(String field, Object value) async {
    try {
      await _settingsRef.update({field: value});

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengaturan berhasil disimpan.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pengaturan: $error'),
          backgroundColor: Colors.red,
        ),
      );

      await _loadSettings();
    }
  }

  // ==========================================
  // LOGOUT ADMIN
  // ==========================================

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Keluar Admin',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Apakah kamu yakin ingin keluar dari akun Admin?',
            style: GoogleFonts.plusJakartaSans(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal keluar: $e')),
      );
    }
  }

  // ==========================================
  // TAMPILAN HALAMAN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    if (_settingsLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryBlue),
      );
    }

    if (_settingsError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 42),
              const SizedBox(height: 12),
              Text(
                'Gagal memuat pengaturan Admin.',
                style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.darkBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _settingsError!,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.muted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _settingsLoading = true;
                    _settingsError = null;
                  });
                  _loadSettings();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. HEADER BERSIH ────────────────────────────────────
          Text(
            'Pengaturan',
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF0C223E),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 18),

          // ── AKUN ADMIN ──────────────────────────────────────────
          _sectionTitle('Akun Admin'),
          const SizedBox(height: 10),

          Container(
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
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'P',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF1258C7),
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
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
                        'Admin ParkSpot',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF0C223E),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Petugas Keamanan Kampus',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF64748B),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFF16A34A),
                  size: 22,
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ── 2. KELOLA KAPASITAS PARKIR (2 KOLOM SEJAJAR) ────────
          const AdminCapacitySettings(),

          const SizedBox(height: 22),

          // ── 3. KELOLA QR CODE (GRID 2x2) ────────────────────────
          _sectionTitle('Kelola QR Code'),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(child: _buildQrGridCard(_qrCodes[0])),
              const SizedBox(width: 10),
              Expanded(child: _buildQrGridCard(_qrCodes[1])),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildQrGridCard(_qrCodes[2])),
              const SizedBox(width: 10),
              Expanded(child: _buildQrGridCard(_qrCodes[3])),
            ],
          ),

          const SizedBox(height: 22),

          // ── 4. PREFERENSI & RESET (1 KARTU TERKELOMPOK) ─────────
          _sectionTitle('Preferensi & Reset'),
          const SizedBox(height: 10),

          Container(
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
              children: [
                // Baris 1: Notifikasi Parkiran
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
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF2FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: Color(0xFF1258C7),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Notifikasi Parkiran',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF0C223E),
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Peringatan saat parkiran hampir penuh.',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF64748B),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: _notificationsEnabled,
                        onChanged: (value) {
                          setState(() {
                            _notificationsEnabled = value;
                          });
                          _saveSetting('notificationsEnabled', value);
                        },
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFF1258C7),
                      ),
                    ],
                  ),
                ),

                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: Color(0xFFF1F5F9),
                ),

                // Baris 2: Batas Hampir Penuh (Dropdown Pill)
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
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4E5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFD97706),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Batas Hampir Penuh',
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF0C223E),
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0xFFDCE6F5),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _fullParkingLimit,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: Color(0xFF475569),
                            ),
                            isDense: true,
                            borderRadius: BorderRadius.circular(14),
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF0C223E),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: '5 slot',
                                child: Text('Tersisa 5 slot'),
                              ),
                              DropdownMenuItem(
                                value: '10%',
                                child: Text('Keterisian 90%'),
                              ),
                              DropdownMenuItem(
                                value: '5%',
                                child: Text('Keterisian 95%'),
                              ),
                            ],
                            onChanged: _notificationsEnabled
                                ? (value) {
                                    if (value != null) {
                                      setState(() {
                                        _fullParkingLimit = value;
                                      });
                                      _saveSetting('fullParkingLimit', value);
                                    }
                                  }
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: Color(0xFFF1F5F9),
                ),

                // Baris 3: Reset Otomatis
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
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF2FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.history_rounded,
                          color: Color(0xFF1258C7),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reset Otomatis',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF0C223E),
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Setiap hari pukul 00:00',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFF64748B),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: _autoResetEnabled,
                        onChanged: (value) {
                          setState(() {
                            _autoResetEnabled = value;
                          });
                          _saveSetting('autoResetEnabled', value);
                        },
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFF1258C7),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ── 5. TOMBOL KELUAR AKUN ───────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(
                Icons.logout_rounded,
                size: 18,
                color: Color(0xFFDC2626),
              ),
              label: Text(
                'Keluar Akun',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFDC2626),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFFEE2E2),
                side: const BorderSide(
                  color: Color(0xFFFECACA),
                  width: 1.2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // KARTU QR CODE RINGKAS (GRID 2x2)
  // ==========================================

  Widget _buildQrGridCard(_QrCodeItem qr) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8EEF8)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0C223E).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox.square(
              dimension: 40,
              child: QrImageView(
                data: qr.data,
                version: QrVersions.auto,
                size: 40,
                padding: EdgeInsets.zero,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  qr.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF0C223E),
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    GestureDetector(
                      onTap: () => _showQrPreview(qr),
                      child: Text(
                        'Lihat',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF1258C7),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '•',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF94A3B8),
                        fontSize: 11,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _downloadQr(qr),
                      child: Text(
                        'Unduh',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF1258C7),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PREVIEW QR CODE
  // ==========================================

  void _showQrPreview(_QrCodeItem qr) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    qr.title,
                    style: GoogleFonts.plusJakartaSans(
                      color: AppTheme.darkBlue,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    qr.location,
                    style: GoogleFonts.plusJakartaSans(
                      color: AppTheme.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox.square(
                    dimension: 230,
                    child: QrImageView(
                      data: qr.data,
                      version: QrVersions.auto,
                      size: 230,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SelectableText(
                    qr.data,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: AppTheme.muted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        child: const Text('Tutup'),
                      ),
                      FilledButton.icon(
                        onPressed: () => _downloadQr(qr),
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Unduh PNG'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // DOWNLOAD QR CODE
  // ==========================================

  Future<void> _downloadQr(_QrCodeItem qr) async {
    try {
      final painter = QrPainter(
        data: qr.data,
        version: QrVersions.auto,
        gapless: false,
      );

      final imageData = await painter.toImageData(
        1200,
        format: ui.ImageByteFormat.png,
      );

      if (imageData == null) {
        throw Exception('Gagal membuat gambar QR Code.');
      }

      final pngBytes = imageData.buffer.asUint8List(
        imageData.offsetInBytes,
        imageData.lengthInBytes,
      );

      await FileSaver.instance.saveFile(
        name: qr.fileName,
        bytes: pngBytes,
        fileExtension: 'png',
        mimeType: MimeType.png,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green,
          content: Text('${qr.title} berhasil diunduh.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Gagal mengunduh QR: $error'),
        ),
      );
    }
  }

  // ==========================================
  // JUDUL BAGIAN
  // ==========================================

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        color: const Color(0xFF0C223E),
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

// ==========================================
// MODEL QR CODE
// ==========================================

class _QrCodeItem {
  final String title;
  final String location;
  final String data;
  final String fileName;

  const _QrCodeItem({
    required this.title,
    required this.location,
    required this.data,
    required this.fileName,
  });
}
