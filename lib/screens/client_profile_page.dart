import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import '../widgets/soft_ui.dart';
import '../services/auth_service.dart';
import '../services/stnk_storage_service.dart';

class ClientProfilePage extends StatefulWidget {
  const ClientProfilePage({super.key});

  @override
  State<ClientProfilePage> createState() => _ClientProfilePageState();
}

class _ClientProfilePageState extends State<ClientProfilePage> {
  final AuthService _authService = AuthService();
  final StnkStorageService _stnkService = StnkStorageService();

  Future<Map<String, dynamic>>? _profileFuture;

  bool _showStnk = false;
  bool _loadingStnk = false;
  String? _stnkUrl;

  @override
  void initState() {
    super.initState();
    _refreshProfile();
  }

  // Mengambil data profil dari Firestore.
  Future<Map<String, dynamic>> _loadProfile() async {
    final initialUser = FirebaseAuth.instance.currentUser;

    if (initialUser == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    try {
      await initialUser.reload();
    } catch (_) {
      // Tetap coba mengambil profil jika reload gagal.
    }

    final user = FirebaseAuth.instance.currentUser ?? initialUser;

    final documentRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);

    final snapshot = await documentRef.get();

    if (!snapshot.exists || snapshot.data() == null) {
      throw Exception('Data profil tidak ditemukan.');
    }

    final data = snapshot.data()!;

    // Sinkronkan email Firestore setelah email baru
    // berhasil diverifikasi dan diperbarui oleh Firebase.
    if (user.email != null &&
        user.email!.trim().toLowerCase() !=
            (data['email'] ?? '').toString().trim().toLowerCase()) {
      await documentRef.update({
        'email': user.email,
        'pendingEmail': FieldValue.delete(),
        'emailUpdatedAt': FieldValue.serverTimestamp(),
      });

      data['email'] = user.email;
      data.remove('pendingEmail');
    }

    return data;
  }

  void _refreshProfile() {
    setState(() {
      _showStnk = false;
      _stnkUrl = null;
      _loadingStnk = false;
      _profileFuture = _loadProfile();
    });
  }

  // Menampilkan atau menyembunyikan foto STNK.
  Future<void> _toggleStnk(String? path) async {
    if (path == null || path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto STNK belum tersedia.')),
      );
      return;
    }

    if (_showStnk) {
      setState(() {
        _showStnk = false;
        _stnkUrl = null;
      });
      return;
    }

    setState(() => _loadingStnk = true);

    try {
      final url = await _stnkService.getStnkSignedUrl(path);

      if (!mounted) return;

      setState(() {
        _stnkUrl = url;
        _showStnk = true;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal menampilkan STNK: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingStnk = false);
      }
    }
  }

  // Membuka halaman edit profil.
  Future<void> _openEditPage(Map<String, dynamic> profile) async {
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ClientProfileEditPage(profile: profile),
      ),
    );

    if (!mounted) return;

    if (message != null) {
      _refreshProfile();

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  // Logout.
  Future<void> _logout() async {
    try {
      await _authService.logout();

      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal keluar akun: $e')));
    }
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar Akun'),
          content: const Text('Apakah kamu yakin ingin keluar dari akun?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _logout();
              },
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildProfileSkeleton();
        }

        if (snapshot.hasError) {
          return _buildError(snapshot.error.toString());
        }

        if (!snapshot.hasData) {
          return _buildError('Data profil tidak tersedia.');
        }

        final profile = snapshot.data!;
        final name = profile['name']?.toString() ?? '-';
        final email = profile['email']?.toString() ?? '-';
        final category = profile['category']?.toString() ?? '-';
        final plate = profile['vehiclePlate']?.toString() ?? '-';
        final stnkPath = profile['stnkPhotoPath']?.toString();

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () async => _refreshProfile(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                // ── Avatar + Nama
                Center(
                  child: Column(
                    children: [
                      Container(
                      width: 82,
                      height: 82,
                      decoration: const BoxDecoration(
                        color: Color(0xFFDCE8FD),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        size: 46,
                        color: Color(0xFF1976D2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      plate.isNotEmpty && plate != '-'
                          ? '$category • $plate'
                          : category,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Kartu 1: Informasi Akun
              _sectionTitle('Informasi Akun'),
              const SizedBox(height: 10),
              _groupedCard(
                children: [
                  _groupedItem(
                    icon: Icons.person_outline_rounded,
                    label: 'Nama Lengkap',
                    value: name,
                  ),
                  const _CardDivider(),
                  _groupedItem(
                    icon: Icons.mail_outline_rounded,
                    label: 'Email',
                    value: email,
                  ),
                  const _CardDivider(),
                  _groupedItem(
                    icon: Icons.school_outlined,
                    label: 'Kategori Pengguna',
                    value: category,
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // ── Kartu 2: Kendaraan & STNK
              _sectionTitle('Kendaraan & STNK'),
              const SizedBox(height: 10),
              _groupedCard(
                children: [
                  _groupedItem(
                    icon: Icons.two_wheeler_rounded,
                    label: 'Nomor Kendaraan',
                    value: plate,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: _loadingStnk
                          ? null
                          : () => _toggleStnk(stnkPath),
                      icon: _loadingStnk
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF1976D2),
                              ),
                            )
                          : Icon(
                              _showStnk
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                      label: Text(
                        _loadingStnk
                            ? 'Memuat foto...'
                            : _showStnk
                            ? 'Sembunyikan Foto STNK'
                            : 'Lihat Foto STNK',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1976D2),
                        side: const BorderSide(
                          color: Color(0xFF1976D2),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    child: _showStnk && _stnkUrl != null
                        ? Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                _stnkUrl!,
                                width: double.infinity,
                                fit: BoxFit.contain,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return const SizedBox(
                                    height: 180,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stack) {
                                  return Container(
                                    height: 160,
                                    alignment: Alignment.center,
                                    color: const Color(0xFFF1F5FA),
                                    child: const Text(
                                      'Foto STNK gagal ditampilkan.',
                                      style: TextStyle(color: AppTheme.muted),
                                    ),
                                  );
                                },
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // ── Tombol Edit Profil (Biru Solid)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: () => _openEditPage(profile),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text(
                    'Edit Profil',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1258C7),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // ── Tombol Keluar Akun (Merah Lembut)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _showLogoutDialog,
                  icon: const Icon(
                    Icons.logout_rounded,
                    size: 18,
                    color: Color(0xFFDC2626),
                  ),
                  label: const Text(
                    'Keluar Akun',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFEE2E2),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        );
      },
    );
  }

  // ── Helper widgets ──────────────────────────────────────────────

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppTheme.darkBlue,
      ),
    );
  }

  Widget _groupedCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkBlue.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _groupedItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFEBF3FE),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFF1976D2), size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.darkBlue,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileSkeleton() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Center(
            child: Column(
              children: const [
                SoftShimmer(
                  width: 82,
                height: 82,
                borderRadius: BorderRadius.all(Radius.circular(41)),
              ),
              SizedBox(height: 14),
              SoftShimmer(width: 160, height: 18),
              SizedBox(height: 8),
              SoftShimmer(width: 110, height: 12),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SoftShimmer(width: 120, height: 16),
        const SizedBox(height: 10),
        const SoftShimmer(
          height: 150,
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
        const SizedBox(height: 20),
        const SoftShimmer(width: 130, height: 16),
        const SizedBox(height: 10),
        const SoftShimmer(
          height: 120,
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
        const SizedBox(height: 22),
        const SoftShimmer(
          height: 48,
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        const SizedBox(height: 10),
        const SoftShimmer(
          height: 48,
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 45, color: Colors.red),
            const SizedBox(height: 12),
            const Text(
              'Gagal memuat profil.',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _refreshProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Divider tipis antar baris di dalam kartu ─────────────────────

class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
    );
  }
}

// ── Painter untuk border putus-putus (dashed) ────────────────────

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double radius;

  const DashedBorderPainter({
    this.color = const Color(0xFFCBD5E1),
    this.strokeWidth = 1.2,
    this.dashWidth = 6.0,
    this.dashSpace = 4.0,
    this.radius = 14.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        strokeWidth / 2,
        strokeWidth / 2,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      Radius.circular(radius),
    );

    final path = Path()..addRRect(rrect);
    final dashedPath = Path();

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final length = (distance + dashWidth < metric.length)
            ? dashWidth
            : metric.length - distance;
        dashedPath.addPath(
          metric.extractPath(distance, distance + length),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }

    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.dashWidth != dashWidth ||
      oldDelegate.dashSpace != dashSpace ||
      oldDelegate.radius != radius;
}

// ══════════════════════════════════════════════════════════════════
// HALAMAN EDIT PROFIL CLIENT
// ══════════════════════════════════════════════════════════════════

class ClientProfileEditPage extends StatefulWidget {
  final Map<String, dynamic> profile;

  const ClientProfileEditPage({super.key, required this.profile});

  @override
  State<ClientProfileEditPage> createState() => _ClientProfileEditPageState();
}

class _ClientProfileEditPageState extends State<ClientProfileEditPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _plateController = TextEditingController();

  final ImagePicker _imagePicker = ImagePicker();
  final StnkStorageService _stnkService = StnkStorageService();

  XFile? _newStnkImage;
  Uint8List? _newStnkBytes;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.profile['name']?.toString() ?? '';
    _emailController.text = widget.profile['email']?.toString() ?? '';
    _plateController.text = widget.profile['vehiclePlate']?.toString() ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _plateController.dispose();
    super.dispose();
  }

  // Memilih foto STNK baru.
  Future<void> _pickNewStnk() async {
    if (_isSaving) return;

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );

      if (image == null) return;

      final fileName = image.name.toLowerCase();

      if (!fileName.endsWith('.jpg') &&
          !fileName.endsWith('.jpeg') &&
          !fileName.endsWith('.png')) {
        throw Exception('Foto harus JPG atau PNG.');
      }

      final bytes = await image.readAsBytes();

      if (bytes.isEmpty) throw Exception('File foto kosong.');

      if (bytes.length > 5 * 1024 * 1024) {
        throw Exception('Ukuran foto maksimal 5 MB.');
      }

      if (!mounted) return;

      setState(() {
        _newStnkImage = image;
        _newStnkBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  // Menyimpan perubahan profil.
  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan login kembali.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final uid = user.uid;
      final documentRef =
          FirebaseFirestore.instance.collection('users').doc(uid);

      // Upload foto baru jika pengguna memilihnya.
      String? newPhotoPath;
      if (_newStnkImage != null) {
        newPhotoPath =
            await _stnkService.uploadStnk(_newStnkImage!, userId: uid);
      }

      final updates = <String, dynamic>{
        'name': _nameController.text.trim(),
        'vehiclePlate': _plateController.text.trim().toUpperCase(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (newPhotoPath != null) {
        updates['stnkPhotoPath'] = newPhotoPath;
        updates['stnkUploadedAt'] = FieldValue.serverTimestamp();
      }

      await documentRef.update(updates);

      final newEmail = _emailController.text.trim();
      final currentEmail = user.email?.trim() ?? '';

      var message = 'Profil berhasil diperbarui!';

      if (newEmail.toLowerCase() != currentEmail.toLowerCase()) {
        try {
          await user.verifyBeforeUpdateEmail(newEmail);
          await documentRef.update({
            'pendingEmail': newEmail,
            'emailUpdateRequestedAt': FieldValue.serverTimestamp(),
          });
          message =
              'Data profil berhasil diperbarui. '
              'Tautan verifikasi email telah dikirim ke $newEmail. '
              'Email akan berubah setelah verifikasi selesai.';
        } on FirebaseAuthException catch (e) {
          if (e.code == 'requires-recent-login') {
            message =
                'Nama, kendaraan, dan foto berhasil disimpan. '
                'Untuk mengubah email, silakan login ulang dahulu.';
          } else if (e.code == 'email-already-in-use') {
            message =
                'Data profil berhasil disimpan, tetapi email baru '
                'sudah digunakan akun lain.';
          } else {
            message =
                'Data profil berhasil disimpan, tetapi verifikasi '
                'email gagal: ${e.message ?? e.code}';
          }
        } catch (_) {
          message =
              'Data profil berhasil disimpan, tetapi email belum '
              'dapat diperbarui. Silakan coba lagi.';
        }
      }

      if (!mounted) return;
      Navigator.pop(context, message);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('Gagal memperbarui profil: ${e.message ?? e.code}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal menyimpan perubahan: '
            '${e.toString().replaceFirst('Exception: ', '')}',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppTheme.darkBlue,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Edit Profil',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppTheme.darkBlue,
          ),
        ),
      ),
      body: SoftPageBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                // ── Kartu 1: Informasi Akun ──────────────────────
                _editSectionTitle('Informasi Akun'),
                const SizedBox(height: 10),
                _editCard(
                  children: [
                    // Nama Lengkap
                    _inlineField(
                      icon: Icons.person_outline_rounded,
                      label: 'Nama Lengkap',
                      child: TextFormField(
                        controller: _nameController,
                        enabled: !_isSaving,
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkBlue,
                        ),
                        decoration: _inlineInputDecoration(
                          'Masukkan nama lengkap',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Nama wajib diisi.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const _CardDivider(),

                    // Email
                    _inlineField(
                      icon: Icons.mail_outline_rounded,
                      label: 'Email',
                      child: TextFormField(
                        controller: _emailController,
                        enabled: !_isSaving,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkBlue,
                        ),
                        decoration: _inlineInputDecoration(
                          'Masukkan email aktif',
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          if (email.isEmpty) return 'Email wajib diisi.';
                          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)) {
                            return 'Format email tidak valid.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Padding(
                      padding: EdgeInsets.only(left: 52),
                      child: Text(
                        'Perubahan email membutuhkan verifikasi melalui tautan yang dikirim Firebase.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.muted,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const _CardDivider(),

                    // Kategori Pengguna (terkunci)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBF3FE),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.school_outlined,
                              color: Color(0xFF1976D2),
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Kategori Pengguna',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.profile['category']
                                          ?.toString() ??
                                      '-',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.darkBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.end,
                            children: const [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 15,
                                color: AppTheme.muted,
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Tidak dapat diubah',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // ── Kartu 2: Kendaraan & STNK ───────────────────
                _editSectionTitle('Kendaraan & STNK'),
                const SizedBox(height: 10),
                _editCard(
                  children: [
                    // Nomor Plat — ikon motor
                    _inlineField(
                      icon: Icons.two_wheeler_rounded,
                      label: 'Nomor Plat Kendaraan',
                      child: TextFormField(
                        controller: _plateController,
                        enabled: !_isSaving,
                        textCapitalization:
                            TextCapitalization.characters,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkBlue,
                          letterSpacing: 0.3,
                        ),
                        decoration: _inlineInputDecoration(
                          'Contoh: BE 1234 XYZ',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Nomor plat wajib diisi.';
                          }
                          return null;
                        },
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Label Ganti Foto STNK
                    const Text(
                      'Ganti Foto STNK',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Kotak dashed border
                    CustomPaint(
                      painter: const DashedBorderPainter(
                        color: Color(0xFFCBD5E1),
                        strokeWidth: 1.2,
                        dashWidth: 6,
                        dashSpace: 4,
                        radius: 14,
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        child: Column(
                          children: [
                            if (_newStnkBytes != null)
                              ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(10),
                                child: Image.memory(
                                  _newStnkBytes!,
                                  height: 160,
                                  width: double.infinity,
                                  fit: BoxFit.contain,
                                ),
                              )
                            else
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius:
                                      BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.file_present_outlined,
                                  size: 26,
                                  color: AppTheme.muted,
                                ),
                              ),
                            const SizedBox(height: 10),
                            Text(
                              _newStnkImage?.name ??
                                  'Belum ada foto STNK baru',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppTheme.muted,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed:
                                  _isSaving ? null : _pickNewStnk,
                              icon: const Icon(
                                Icons.file_upload_outlined,
                                size: 16,
                              ),
                              label: Text(
                                _newStnkImage == null
                                    ? 'Pilih Foto STNK Baru'
                                    : 'Ganti Pilihan Foto',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    const Color(0xFF1976D2),
                                side: const BorderSide(
                                  color: Color(0xFF1976D2),
                                  width: 1.2,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(20),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'JPG atau PNG, maksimal 5 MB.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.muted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Foto lama tetap digunakan jika kamu tidak memilih foto baru.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ── Tombol Simpan Perubahan ───────────────────────
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _saveProfile,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: Text(
                      _isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1258C7),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Helper widgets ──────────────────────────────────────────────

  InputDecoration _inlineInputDecoration(String hintText) {
    return InputDecoration(
      isDense: true,
      filled: false,
      contentPadding: const EdgeInsets.only(top: 4, bottom: 2),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF1976D2), width: 1.4),
      ),
      errorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 1.2),
      ),
      focusedErrorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 1.4),
      ),
      hintText: hintText,
      hintStyle: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: AppTheme.muted,
      ),
    );
  }

  Widget _editSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppTheme.darkBlue,
      ),
    );
  }

  Widget _editCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkBlue.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _inlineField({
    required IconData icon,
    required String label,
    required Widget child,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFEBF3FE),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFF1976D2), size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.muted,
                ),
              ),
              child,
            ],
          ),
        ),
      ],
    );
  }
}
