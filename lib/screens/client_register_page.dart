import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/stnk_storage_service.dart';
import 'client_dashboard_page.dart';

class ClientRegisterPage extends StatefulWidget {
  final User? initialGoogleUser;

  const ClientRegisterPage({super.key, this.initialGoogleUser});

  @override
  State<ClientRegisterPage> createState() => _ClientRegisterPageState();
}

class _ClientRegisterPageState extends State<ClientRegisterPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _plateController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final AuthService _authService = AuthService();
  final StnkStorageService _stnkStorageService = StnkStorageService();
  final ImagePicker _imagePicker = ImagePicker();

  String _role = 'Mahasiswa';
  bool _hidePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  User? _connectedGoogleUser;

  XFile? _stnkImage;
  Uint8List? _stnkImageBytes;

  static const int _maxImageSize = 5 * 1024 * 1024;

  // Domain resmi yang diizinkan agar pengguna memakai akun email aktif sehari-hari.
  static const List<String> _allowedEmailDomains = [
    'gmail.com',
    'googlemail.com',
    'teknokrat.ac.id',
    'yahoo.com',
    'yahoo.co.id',
    'outlook.com',
    'hotmail.com',
    'icloud.com',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialGoogleUser != null) {
      _applyGoogleUser(widget.initialGoogleUser!);
    }
  }

  void _applyGoogleUser(User user) {
    _connectedGoogleUser = user;
    _emailController.text = user.email ?? '';
    if (_nameController.text.trim().isEmpty &&
        (user.displayName ?? '').trim().isNotEmpty) {
      _nameController.text = user.displayName!.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _plateController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool _isTrustedEmailDomain(String email) {
    final parts = email.toLowerCase().split('@');
    if (parts.length != 2) return false;
    final domain = parts[1];
    return _allowedEmailDomains.any(
      (allowed) => domain == allowed || domain.endsWith('.$allowed'),
    );
  }

  void _showSnackBar(
    String message, {
    Color backgroundColor = const Color(0xFFEF4444),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.plusJakartaSans(fontSize: 13),
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Menghubungkan akun Gmail yang sudah ada di perangkat/browser pengguna.
  Future<void> _connectWithGoogle() async {
    if (_isLoading || _isGoogleLoading) return;

    setState(() => _isGoogleLoading = true);

    try {
      final credential = await _authService.signInWithGoogle(rememberMe: true);
      final user = credential.user;

      if (user == null) {
        throw Exception('Gagal mengambil data akun Google.');
      }

      // Cek apakah akun Gmail ini sudah terdaftar lengkap di Firestore.
      final existingDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      if (existingDoc.exists &&
          (existingDoc.data()?['stnkPhotoPath'] ?? '').toString().isNotEmpty) {
        await _authService.completeClientSession(
          uid: user.uid,
          rememberMe: true,
        );

        if (!mounted) return;
        _showSnackBar(
          'Akun Gmail sudah terdaftar. Mengarahkan ke Beranda...',
          backgroundColor: const Color(0xFF10B981),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const ClientDashboardPage()),
          (route) => false,
        );
        return;
      }

      setState(() {
        _applyGoogleUser(user);
      });

      _showSnackBar(
        'Akun Gmail ${user.email} terhubung! Lengkapi data kendaraan & STNK di bawah.',
        backgroundColor: const Color(0xFF1258C7),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'popup-closed-by-user' || e.code == 'canceled') {
        return;
      }
      _showSnackBar('Gagal menghubungkan akun Google (${e.code}).');
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!msg.toLowerCase().contains('cancel')) {
        _showSnackBar('Gagal memilih akun Google: $msg');
      }
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  // Memutuskan pilihan akun Google jika ingin ganti cara daftar.
  Future<void> _disconnectGoogleAccount() async {
    await _authService.logout();
    if (!mounted) return;
    setState(() {
      _connectedGoogleUser = null;
      _emailController.clear();
    });
  }

  // Memilih foto STNK dari galeri.
  Future<void> _pickStnkImage() async {
    if (_isLoading || _isGoogleLoading) return;

    try {
      final pickedImage = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );

      if (pickedImage == null) return;

      final fileName = pickedImage.name.toLowerCase();

      if (!fileName.endsWith('.jpg') &&
          !fileName.endsWith('.jpeg') &&
          !fileName.endsWith('.png')) {
        throw Exception('Foto harus berformat JPG, JPEG, atau PNG.');
      }

      final bytes = await pickedImage.readAsBytes();

      if (bytes.isEmpty) {
        throw Exception('File foto kosong.');
      }

      if (bytes.length > _maxImageSize) {
        throw Exception('Ukuran foto maksimal 5 MB.');
      }

      if (!mounted) return;

      setState(() {
        _stnkImage = pickedImage;
        _stnkImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _removeStnkImage() {
    setState(() {
      _stnkImage = null;
      _stnkImageBytes = null;
    });
  }

  // Dialog konfirmasi bahwa tautan verifikasi telah dikirim ke Gmail pengguna.
  Future<void> _showVerificationSentDialog(String email) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEF4FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mark_email_unread_rounded,
                      color: Color(0xFF1258C7),
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Verifikasi Email Gmail Kamu',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0C223E),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Tautan verifikasi telah dikirim ke:\n$email\n\nBuka aplikasi Gmail kamu, klik tautan verifikasi tersebut, lalu silakan masuk kembali ke ParkSpot.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: const Color(0xFF536780),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1258C7),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: Text(
                        'Mengerti, Lanjut ke Login',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Proses registrasi pengguna (mendukung jalur Akun Google maupun Email Manual).
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    if (_stnkImage == null) {
      _showSnackBar(
        'Silakan upload foto STNK terlebih dahulu.',
        backgroundColor: const Color(0xFFF59E0B),
      );
      return;
    }

    setState(() => _isLoading = true);

    final bool isGoogleFlow = _connectedGoogleUser != null;
    User? createdManualUser;

    try {
      User? activeUser;

      if (isGoogleFlow) {
        activeUser = _connectedGoogleUser;
      } else {
        // 1. Membuat akun Firebase Authentication (jalur manual).
        final credential = await _authService.register(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        createdManualUser = credential.user;
        activeUser = createdManualUser;
      }

      if (activeUser == null) {
        throw Exception('Akun gagal dibuat.');
      }

      final finalEmail = (activeUser.email ?? _emailController.text).trim();

      // 2. Upload foto STNK ke Supabase Storage.
      final stnkPhotoPath = await _stnkStorageService.uploadStnk(
        _stnkImage!,
        userId: activeUser.uid,
      );

      // 3. Menyimpan profil pengguna dan path foto ke Firestore (struktur tetap 100% sama).
      await FirebaseFirestore.instance
          .collection('users')
          .doc(activeUser.uid)
          .set({
            'uid': activeUser.uid,
            'name': _nameController.text.trim(),
            'vehiclePlate': _plateController.text.trim().toUpperCase(),
            'category': _role,
            'email': finalEmail,
            'stnkPhotoPath': stnkPhotoPath,
            'createdAt': FieldValue.serverTimestamp(),
            'stnkUploadedAt': FieldValue.serverTimestamp(),
          });

      if (isGoogleFlow) {
        // Akun Google sudah terverifikasi otomatis oleh Google -> langsung masuk Dashboard.
        await _authService.completeClientSession(
          uid: activeUser.uid,
          rememberMe: true,
        );

        if (!mounted) return;
        _showSnackBar(
          'Pendaftaran dengan Google berhasil!',
          backgroundColor: const Color(0xFF10B981),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const ClientDashboardPage()),
          (route) => false,
        );
      } else {
        // Jalur manual: kirim email verifikasi ke Gmail dan tahan sesi sampai diverifikasi.
        try {
          await activeUser.sendEmailVerification();
        } catch (_) {}

        await _authService.logout();

        if (!mounted) return;
        await _showVerificationSentDialog(finalEmail);

        if (!mounted) return;
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message = 'Email ini sudah terdaftar.';
          break;
        case 'invalid-email':
          message = 'Format email tidak valid.';
          break;
        case 'weak-password':
          message = 'Password terlalu lemah. Gunakan minimal 6 karakter.';
          break;
        case 'network-request-failed':
          message = 'Periksa koneksi internet kamu.';
          break;
        default:
          message = 'Pendaftaran gagal. Silakan coba lagi.';
      }

      _showSnackBar(message);
    } catch (e) {
      if (createdManualUser != null) {
        try {
          await createdManualUser.delete();
        } catch (_) {}
      }

      if (!mounted) return;
      final errorMessage = e.toString().replaceFirst('Exception: ', '');
      _showSnackBar('Pendaftaran gagal: $errorMessage');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isGoogleConnected = _connectedGoogleUser != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF8FBFF), Color(0xFFEEF4FF)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ── TOP BAR: BACK BUTTON ──
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: () => Navigator.maybePop(context),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE5EDF6)),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF1258C7,
                            ).withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Color(0xFF0C223E),
                      ),
                    ),
                  ),
                ),
              ),

              // ── MAIN CONTENT (SCROLLABLE) ──
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 450),
                      child: Column(
                        children: [
                          // Logo ParkSpot
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF1258C7,
                                  ).withValues(alpha: 0.12),
                                  blurRadius: 18,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/images/parkspot_logo.png',
                              width: 64,
                              height: 64,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Judul & Tagline
                          Text(
                            'Buat Akun Baru',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0C223E),
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Smart Parking for Campus',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1258C7),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'Gunakan akun Gmail aktif milikmu dan lengkapi identitas kendaraan untuk akses parkir.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                color: const Color(0xFF536780),
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),

                          // ── FORM CARD ──
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: const Color(0xFFE5EDF6),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF1258C7,
                                  ).withValues(alpha: 0.08),
                                  blurRadius: 22,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(22),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Tombol Cepat Pilih Akun Google dari Perangkat
                                  if (!isGoogleConnected) ...[
                                    SizedBox(
                                      width: double.infinity,
                                      height: 48,
                                      child: OutlinedButton.icon(
                                        onPressed:
                                            (_isLoading || _isGoogleLoading)
                                            ? null
                                            : _connectWithGoogle,
                                        icon: _isGoogleLoading
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2.2,
                                                      color: Color(0xFF1258C7),
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.g_mobiledata_rounded,
                                                size: 28,
                                                color: Color(0xFF1258C7),
                                              ),
                                        label: Text(
                                          'Pilih Akun Gmail dari Perangkat',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF0C223E),
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFFF8FBFF,
                                          ),
                                          side: const BorderSide(
                                            color: Color(0xFFCBD5E1),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              30,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        const Expanded(
                                          child: Divider(
                                            color: Color(0xFFE5EDF6),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          child: Text(
                                            'atau buat password baru',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11.5,
                                              color: const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ),
                                        const Expanded(
                                          child: Divider(
                                            color: Color(0xFFE5EDF6),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),
                                  ] else ...[
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFECFDF5),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: const Color(0xFFA7F3D0),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.verified_user_rounded,
                                            color: Color(0xFF059669),
                                            size: 22,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Akun Gmail Terhubung',
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: const Color(
                                                          0xFF065F46,
                                                        ),
                                                      ),
                                                ),
                                                Text(
                                                  _connectedGoogleUser?.email ??
                                                      '',
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        fontSize: 12,
                                                        color: const Color(
                                                          0xFF047857,
                                                        ),
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: _isLoading
                                                ? null
                                                : _disconnectGoogleAccount,
                                            child: Text(
                                              'Ganti',
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(
                                                      0xFF1258C7,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                  ],

                                  // Section: Informasi Pribadi & Kendaraan
                                  _buildSectionHeader(
                                    icon: Icons.badge_outlined,
                                    title: 'Informasi Akun & Kendaraan',
                                  ),
                                  const SizedBox(height: 16),

                                  // Nama Lengkap
                                  _buildFieldLabel('Nama Lengkap'),
                                  TextFormField(
                                    controller: _nameController,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      color: const Color(0xFF0C223E),
                                    ),
                                    decoration: _inputDecoration(
                                      hintText: 'Contoh: Ahmad Fauzi',
                                      prefixIcon: Icons.person_outline_rounded,
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Nama wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),

                                  // Nomor Plat Kendaraan
                                  _buildFieldLabel('Nomor Plat Kendaraan'),
                                  TextFormField(
                                    controller: _plateController,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                      color: const Color(0xFF0C223E),
                                    ),
                                    decoration: _inputDecoration(
                                      hintText: 'Contoh: BE 1234 XYZ',
                                      prefixIcon: Icons.directions_car_outlined,
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Nomor plat wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),

                                  // Kategori / Role
                                  _buildFieldLabel('Daftar Sebagai'),
                                  DropdownButtonFormField<String>(
                                    initialValue: _role,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      color: const Color(0xFF0C223E),
                                    ),
                                    decoration: _inputDecoration(
                                      hintText: 'Pilih role',
                                      prefixIcon: Icons.work_outline_rounded,
                                    ),
                                    dropdownColor: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'Mahasiswa',
                                        child: Text('Mahasiswa'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'Dosen',
                                        child: Text('Dosen / Staf'),
                                      ),
                                    ],
                                    onChanged: _isLoading
                                        ? null
                                        : (value) {
                                            if (value != null) {
                                              setState(() {
                                                _role = value;
                                              });
                                            }
                                          },
                                  ),
                                  const SizedBox(height: 16),

                                  // Upload STNK
                                  _buildFieldLabel('Foto STNK Kendaraan'),
                                  _buildStnkUploadCard(),

                                  // Bagian Email & Password hanya tampil jika daftar manual
                                  if (!isGoogleConnected) ...[
                                    const SizedBox(height: 20),
                                    _buildSectionHeader(
                                      icon: Icons.shield_outlined,
                                      title: 'Keamanan & Verifikasi Email',
                                    ),
                                    const SizedBox(height: 16),

                                    // Email
                                    _buildFieldLabel(
                                      'Email Gmail / Kampus Aktif',
                                    ),
                                    TextFormField(
                                      controller: _emailController,
                                      keyboardType: TextInputType.emailAddress,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13.5,
                                        color: const Color(0xFF0C223E),
                                      ),
                                      decoration: _inputDecoration(
                                        hintText: 'nama@gmail.com',
                                        prefixIcon:
                                            Icons.alternate_email_rounded,
                                      ),
                                      validator: (value) {
                                        final email = value?.trim() ?? '';
                                        if (email.isEmpty) {
                                          return 'Email wajib diisi';
                                        }
                                        if (!RegExp(
                                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                        ).hasMatch(email)) {
                                          return 'Format email tidak valid';
                                        }
                                        if (!_isTrustedEmailDomain(email)) {
                                          return 'Gunakan email Gmail (@gmail.com) atau kampus aktif';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 16),

                                    // Password
                                    _buildFieldLabel('Password Akun ParkSpot'),
                                    TextFormField(
                                      controller: _passwordController,
                                      obscureText: _hidePassword,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13.5,
                                        color: const Color(0xFF0C223E),
                                      ),
                                      decoration: _inputDecoration(
                                        hintText:
                                            'Buat password baru (min. 6 karakter)',
                                        prefixIcon: Icons.lock_outline_rounded,
                                        suffixIcon: IconButton(
                                          onPressed: _isLoading
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _hidePassword =
                                                        !_hidePassword;
                                                  });
                                                },
                                          icon: Icon(
                                            _hidePassword
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: const Color(0xFF6B7280),
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Password wajib diisi';
                                        }
                                        if (value.length < 6) {
                                          return 'Password minimal 6 karakter';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Padding(
                                          padding: EdgeInsets.only(top: 1.5),
                                          child: Icon(
                                            Icons.info_outline_rounded,
                                            size: 14,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Buat password baru khusus untuk aplikasi ParkSpot.',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11.5,
                                              color: const Color(0xFF64748B),
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 26),

                                  // Tombol Registrasi
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: ElevatedButton(
                                      onPressed:
                                          (_isLoading || _isGoogleLoading)
                                          ? null
                                          : _register,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFF1258C7,
                                        ),
                                        foregroundColor: Colors.white,
                                        elevation: 4,
                                        shadowColor: const Color(
                                          0xFF1258C7,
                                        ).withValues(alpha: 0.35),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            30,
                                          ),
                                        ),
                                      ),
                                      child: _isLoading
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.4,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const Icon(
                                                  Icons
                                                      .person_add_alt_1_rounded,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  isGoogleConnected
                                                      ? 'Selesaikan Pendaftaran'
                                                      : 'Daftar Sekarang',
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  // Sudah punya akun? Masuk
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Sudah punya akun? ',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12.5,
                                          color: const Color(0xFF6B7280),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: _isLoading
                                            ? null
                                            : () => Navigator.pop(context),
                                        child: Text(
                                          'Masuk',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF1258C7),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── FOOTER COPYRIGHT ──
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'ParkSpot © 2026',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({required IconData icon, required String title}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF1258C7).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF1258C7)),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0C223E),
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF0C223E),
        ),
      ),
    );
  }

  Widget _buildStnkUploadCard() {
    final bool hasImage = _stnkImageBytes != null;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasImage ? const Color(0xFF1258C7) : const Color(0xFFE5EDF6),
          width: hasImage ? 1.4 : 1.0,
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          if (hasImage) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                _stnkImageBytes!,
                width: double.infinity,
                height: 170,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF10B981),
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _stnkImage?.name ?? 'Foto STNK terpilih',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF2B4666),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _pickStnkImage,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(
                      'Ganti Foto',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1258C7),
                      side: const BorderSide(color: Color(0xFF1258C7)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _removeStnkImage,
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: Text(
                      'Hapus',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      side: const BorderSide(color: Color(0xFFEF4444)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1258C7).withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_upload_outlined,
                size: 32,
                color: Color(0xFF1258C7),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Unggah Foto STNK Asli',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0C223E),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Format JPG/PNG, ukuran maksimal 5 MB',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickStnkImage,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: Text(
                'Pilih Foto STNK',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1258C7),
                elevation: 0,
                side: const BorderSide(color: Color(0xFF1258C7), width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.plusJakartaSans(
        fontSize: 13,
        color: const Color(0xFF94A3B8),
      ),
      filled: true,
      fillColor: const Color(0xFFF8FBFF),
      prefixIcon: Icon(prefixIcon, color: const Color(0xFF1258C7), size: 20),
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE5EDF6)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE5EDF6)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF1258C7), width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.6),
      ),
    );
  }
}
