
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  // ==========================================
  // PALET WARNA PARKSPOT (SOFT BLUE)
  // ==========================================

  // Biru utama yang lebih lembut untuk aksen, ikon, dan progres.
  static const Color primaryBlue = Color(0xFF5B8DEF);

  // Biru yang sedikit lebih pekat untuk tombol dan teks penting,
  // agar tetap nyaman dibaca.
  static const Color primaryStrong = Color(0xFF4A73D9);
  static const Color primaryDeep = Color(0xFF3B5FB8);

  // Biru navy lembut untuk teks.
  static const Color darkBlue = Color(0xFF2B4666);

  // Latar belakang dengan sentuhan biru sangat muda.
  static const Color background = Color(0xFFF5F9FF);
  static const Color cardWhite = Colors.white;

  // Warna pendukung.
  static const Color softBlue = Color(0xFFEAF2FF);
  static const Color softBlueStrong = Color(0xFFDCE9FF);
  static const Color border = Color(0xFFE4ECF9);
  static const Color muted = Color(0xFF7C8FA8);

  // Warna status parkir yang lebih lembut.
  static const Color slotAvailable = Color(0xFF47B881);
  static const Color slotOccupied = Color(0xFFEF6B6B);
  static const Color warning = Color(0xFFF2B45C);

  // ==========================================
  // GRADIEN
  // ==========================================

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6F9BF3), Color(0xFF4A73D9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient deepGradient = LinearGradient(
    colors: [Color(0xFF5B8DEF), Color(0xFF3B5FB8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softGradient = LinearGradient(
    colors: [Color(0xFFF8FBFF), Color(0xFFEDF4FF)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x144A73D9),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  // ==========================================
  // TEMA UTAMA
  // ==========================================

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: primaryStrong,
      secondary: primaryBlue,
      surface: cardWhite,
      error: slotOccupied,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      splashFactory: InkRipple.splashFactory,

      // Font Poppins untuk seluruh aplikasi.
      textTheme: GoogleFonts.poppinsTextTheme().apply(
        bodyColor: darkBlue,
        displayColor: darkBlue,
      ),

      // Transisi halaman yang lembut (fade + slide halus).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _SoftPageTransitionsBuilder(),
          TargetPlatform.iOS: _SoftPageTransitionsBuilder(),
          TargetPlatform.linux: _SoftPageTransitionsBuilder(),
          TargetPlatform.macOS: _SoftPageTransitionsBuilder(),
          TargetPlatform.windows: _SoftPageTransitionsBuilder(),
          TargetPlatform.fuchsia: _SoftPageTransitionsBuilder(),
        },
      ),

      // AppBar.
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: darkBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: darkBlue,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),

      // Kartu putih dengan sudut membulat dan bayangan biru tipis.
      cardTheme: CardThemeData(
        color: cardWhite,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x144A73D9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: border),
        ),
      ),

      // Form input.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF9FBFF),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: const TextStyle(color: muted, fontSize: 13),
        prefixIconColor: primaryBlue,
        suffixIconColor: primaryBlue,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: slotOccupied),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: slotOccupied, width: 1.5),
        ),
      ),

      // Tombol utama.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryStrong,
          foregroundColor: Colors.white,
          disabledBackgroundColor: softBlueStrong,
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Tombol garis luar.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryStrong,
          minimumSize: const Size(double.infinity, 50),
          side: const BorderSide(color: Color(0xFFBFD4F7)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryStrong,
          textStyle: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Navigasi bawah.
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        indicatorColor: softBlueStrong,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primaryStrong : muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? primaryStrong : muted,
          );
        }),
      ),

      // Snackbar mengambang.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: darkBlue,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          height: 1.4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        elevation: 4,
      ),

      // Dialog.
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: const Color(0x1F4A73D9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: GoogleFonts.poppins(
          color: darkBlue,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: GoogleFonts.poppins(
          color: muted,
          fontSize: 13,
          height: 1.5,
        ),
      ),

      // Chip filter.
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: softBlueStrong,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: GoogleFonts.poppins(
          fontSize: 12,
          color: muted,
        ),
        secondaryLabelStyle: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: primaryStrong,
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primaryBlue,
        linearTrackColor: softBlue,
        circularTrackColor: softBlue,
      ),
    );
  }
}

/// Transisi halaman: fade lembut dengan sedikit gerakan ke atas.
class _SoftPageTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
