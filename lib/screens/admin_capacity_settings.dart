import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

class AdminCapacitySettings extends StatelessWidget {
  const AdminCapacitySettings({super.key});

  final String _collectionName = 'parking_locations';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kelola Kapasitas Parkir',
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF0C223E),
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection(_collectionName)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(color: AppTheme.primaryBlue),
                ),
              );
            }

            if (snapshot.hasError) {
              return _buildErrorCard('Gagal mengambil data kapasitas parkir.');
            }

            final locations = {
              for (final doc in snapshot.data?.docs ?? []) doc.id: doc.data(),
            };

            final ictData = locations['ICT'];
            final puData = locations['PU'];

            return Row(
              children: [
                Expanded(
                  child: _buildLocationCard(
                    context,
                    code: 'ICT',
                    name: 'Parkiran ICT',
                    data: ictData,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildLocationCard(
                    context,
                    code: 'PU',
                    name: 'Parkiran PU',
                    data: puData,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ==========================================
  // KARTU LOKASI PARKIR (RINGKAS 2 KOLOM)
  // ==========================================

  Widget _buildLocationCard(
    BuildContext context, {
    required String code,
    required String name,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      return _buildErrorCard('Data $name tidak ditemukan.');
    }

    final capacity = _toInt(data['capacity']);
    final occupied = _toInt(data['occupied']);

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
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF0C223E),
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$capacity Slot',
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF0C223E),
              fontWeight: FontWeight.w800,
              fontSize: 21,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Terisi: $occupied',
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF64748B),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: OutlinedButton(
              onPressed: capacity > 0
                  ? () => _showEditDialog(
                        context,
                        code: code,
                        name: name,
                        currentCapacity: capacity,
                        currentOccupied: occupied,
                      )
                  : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1258C7),
                side: const BorderSide(
                  color: Color(0xFF1258C7),
                  width: 1.2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                padding: EdgeInsets.zero,
              ),
              child: Text(
                'Ubah',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DIALOG UBAH KAPASITAS
  // ==========================================

  Future<void> _showEditDialog(
    BuildContext context, {
    required String code,
    required String name,
    required int currentCapacity,
    required int currentOccupied,
  }) async {
    final controller = TextEditingController(text: currentCapacity.toString());

    String? validationError;

    final newCapacity = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header dialog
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
                              Icons.local_parking_rounded,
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
                                  'Ubah Kapasitas $code',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: const Color(0xFF0C223E),
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  name,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: const Color(0xFF64748B),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      TextField(
                        controller: controller,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF0C223E),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Kapasitas baru',
                          labelStyle: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF64748B),
                            fontSize: 13,
                          ),
                          suffixText: 'slot',
                          suffixStyle: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF64748B),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: const Icon(
                            Icons.local_parking_rounded,
                            color: Color(0xFF1258C7),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF1258C7),
                              width: 1.5,
                            ),
                          ),
                          errorText: validationError,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        'Kendaraan yang sedang terparkir: '
                        '$currentOccupied kendaraan.',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF64748B),
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Tombol Batal & Simpan berdampingan
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                              },
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 46),
                                foregroundColor: const Color(0xFF0C223E),
                                backgroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                  width: 1.2,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                'Batal',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                final value = int.tryParse(
                                  controller.text.trim(),
                                );

                                if (value == null || value <= 0) {
                                  setDialogState(() {
                                    validationError =
                                        'Masukkan angka lebih dari 0.';
                                  });
                                  return;
                                }

                                if (value < currentOccupied) {
                                  setDialogState(() {
                                    validationError =
                                        'Minimal $currentOccupied slot.';
                                  });
                                  return;
                                }

                                Navigator.pop(dialogContext, value);
                              },
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 46),
                                backgroundColor: const Color(0xFF0F56D2),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                'Simpan',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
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
      },
    );

    controller.dispose();

    if (newCapacity == null || !context.mounted) {
      return;
    }

    // ======================================
    // MENYIMPAN KE FIRESTORE
    // ======================================

    try {
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(code)
          .update({'capacity': newCapacity});

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green,
          content: Text(
            'Kapasitas $name berhasil diubah menjadi '
            '$newCapacity slot.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Gagal mengubah kapasitas: $error'),
        ),
      );
    }
  }

  // ==========================================
  // KARTU ERROR
  // ==========================================

  Widget _buildErrorCard(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EEF8)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.orange, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.muted,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MEMBACA ANGKA
  // ==========================================

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
