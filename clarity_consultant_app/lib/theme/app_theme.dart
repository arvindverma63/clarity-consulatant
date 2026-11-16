import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants.dart';

/// Spacing and radius scale used across the app.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double gutter = 20;
}

class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
}

class AppTheme {
  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: GoogleFonts.inter().fontFamily,
    );
    final text = base.textTheme.apply(
      bodyColor: AppConstants.textPrimary,
      displayColor: AppConstants.textPrimary,
    );

    final scheme = ColorScheme.dark(
      primary: AppConstants.primary,
      onPrimary: const Color(0xFF0B0F19),
      primaryContainer: AppConstants.primarySoft,
      onPrimaryContainer: AppConstants.primaryLight,
      secondary: AppConstants.primaryLight,
      onSecondary: const Color(0xFF0B0F19),
      surface: AppConstants.surface,
      onSurface: AppConstants.textPrimary,
      error: AppConstants.callHangup,
      onError: Colors.white,
      outline: AppConstants.border,
      outlineVariant: AppConstants.divider,
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: AppRadius.mdAll,
      borderSide: const BorderSide(color: AppConstants.border),
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppConstants.background,
      canvasColor: AppConstants.surface,
      cardColor: AppConstants.surface,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3, color: AppConstants.textPrimary),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2, color: AppConstants.textPrimary),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: AppConstants.textPrimary),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: AppConstants.textPrimary),
        bodyLarge: text.bodyLarge?.copyWith(color: AppConstants.textPrimary),
        bodyMedium: text.bodyMedium?.copyWith(color: AppConstants.textPrimary),
        bodySmall: text.bodySmall?.copyWith(color: AppConstants.textSecondary),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: AppConstants.textPrimary),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppConstants.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppConstants.textPrimary,
        shape: const Border(bottom: BorderSide(color: AppConstants.divider)),
        titleTextStyle: GoogleFonts.inter(
          color: AppConstants.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppConstants.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: const BorderSide(color: AppConstants.border),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppConstants.divider, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppConstants.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: AppConstants.textMuted),
        labelStyle: const TextStyle(color: AppConstants.textSecondary),
        prefixIconColor: AppConstants.textSecondary,
        border: inputBorder,
        enabledBorder: inputBorder,
        disabledBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppConstants.divider)),
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppConstants.primary, width: 1.5),
        ),
        errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppConstants.callHangup)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppConstants.primary,
          foregroundColor: const Color(0xFF0B0F19),
          disabledBackgroundColor: AppConstants.primary.withValues(alpha: 0.3),
          disabledForegroundColor: Colors.white38,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppConstants.primary,
          foregroundColor: const Color(0xFF0B0F19),
          minimumSize: const Size(64, 48),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppConstants.textPrimary,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          side: const BorderSide(color: AppConstants.border),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppConstants.primaryLight,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppConstants.surface,
        selectedColor: AppConstants.primarySoft,
        side: const BorderSide(color: AppConstants.border),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppConstants.textPrimary),
        secondaryLabelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppConstants.primaryLight),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        showCheckmark: false,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppConstants.textSecondary,
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppConstants.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        titleTextStyle: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppConstants.textPrimary),
        contentTextStyle: GoogleFonts.inter(fontSize: 14, height: 1.5, color: AppConstants.textSecondary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppConstants.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppConstants.surface,
        contentTextStyle: GoogleFonts.inter(fontSize: 14, color: AppConstants.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll, side: const BorderSide(color: AppConstants.border)),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppConstants.surface,
        surfaceTintColor: Colors.transparent,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppConstants.primary),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppConstants.surface,
        indicatorColor: AppConstants.primarySoft,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppConstants.textPrimary)),
      ),
    );
  }

  static ThemeData get light => dark; // Enforce dark theme across all contexts
}
