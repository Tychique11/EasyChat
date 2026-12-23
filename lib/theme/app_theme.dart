import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Palette de référence d'EasyChat.
abstract final class AppColors {
  /// Bleu principal demandé par la maquette claire.
  static const seed = Color(0xFF2451D6);
  static const primary = Color(0xFF2451D6);
  static const header = Color(0xFF2451D6);
  static const lightBackground = Color(0xFFF4F6FB);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE2E6EF);
  static const lightText = Color(0xFF111827);

  /// Vert des indicateurs « en ligne » est neutre dans les nouveaux écrans.
  static const online = Color(0xFF22C55E);

  /// Rouge réservé au seul bouton Raccrocher.
  static const hangUp = Color(0xFFE53935);

  static const darkHeader = Color(0xFF0E0F12);
  static const darkCanvas = Color(0xFF17191D);
  static const darkSurface = Color(0xFF1F2228);
  static const darkSurfaceAlt = Color(0xFF1F2228);
  static const darkBorder = Color(0xFF343840);
  static const darkText = Color(0xFFF5F6F7);
}

/// Thème commun à tous les écrans. Source unique : ne pas dupliquer de styles.
class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark
        ? const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFFF5F6F7),
            onPrimary: Color(0xFF111827),
            primaryContainer: Color(0xFF343840),
            onPrimaryContainer: Color(0xFFF5F6F7),
            secondary: Color(0xFFF5F6F7),
            onSecondary: Color(0xFF111827),
            secondaryContainer: Color(0xFF343840),
            onSecondaryContainer: Color(0xFFF5F6F7),
            tertiary: Color(0xFFF5F6F7),
            onTertiary: Color(0xFF111827),
            tertiaryContainer: Color(0xFF343840),
            onTertiaryContainer: Color(0xFFF5F6F7),
            error: Color(0xFFE53935),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFF3A2022),
            onErrorContainer: Color(0xFFFFB4AB),
            surface: AppColors.darkSurface,
            onSurface: AppColors.darkText,
            surfaceContainerLowest: AppColors.darkCanvas,
            surfaceContainerLow: AppColors.darkCanvas,
            surfaceContainer: AppColors.darkSurface,
            surfaceContainerHigh: AppColors.darkSurfaceAlt,
            surfaceContainerHighest: AppColors.darkSurfaceAlt,
            onSurfaceVariant: Color(0xFFBCC1C8),
            outline: AppColors.darkBorder,
            outlineVariant: AppColors.darkBorder,
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF5F6F7),
            onInverseSurface: Color(0xFF111827),
            inversePrimary: Color(0xFF111827),
          )
        : const ColorScheme(
            brightness: Brightness.light,
            primary: AppColors.primary,
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFDFE7FF),
            onPrimaryContainer: AppColors.primary,
            secondary: AppColors.primary,
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFEAF0FF),
            onSecondaryContainer: AppColors.primary,
            tertiary: AppColors.primary,
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFEAF0FF),
            onTertiaryContainer: AppColors.primary,
            error: Color(0xFFE53935),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFFFE7E5),
            onErrorContainer: Color(0xFF8A1C16),
            surface: AppColors.lightCard,
            onSurface: AppColors.lightText,
            surfaceContainerLowest: AppColors.lightBackground,
            surfaceContainerLow: AppColors.lightCard,
            surfaceContainer: AppColors.lightCard,
            surfaceContainerHigh: AppColors.lightCard,
            surfaceContainerHighest: AppColors.lightCard,
            onSurfaceVariant: Color(0xFF667085),
            outline: AppColors.lightBorder,
            outlineVariant: AppColors.lightBorder,
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF111827),
            onInverseSurface: Color(0xFFFFFFFF),
            inversePrimary: Color(0xFFDFE7FF),
          );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(
        color: scheme.outlineVariant.withValues(alpha: 0.45),
      ),
    );

    final focusedFieldBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: scheme.primary, width: 2),
    );

    return base.copyWith(
      scaffoldBackgroundColor: isDark
          ? AppColors.darkCanvas
          : scheme.surfaceContainerLowest,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      canvasColor: isDark ? AppColors.darkCanvas : scheme.surface,
      textTheme: base.textTheme.copyWith(
        headlineMedium: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleLarge: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.4),
        labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isDark ? AppColors.darkHeader : AppColors.header,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.darkText : Colors.white,
        ),
        iconTheme: IconThemeData(
          color: isDark ? AppColors.darkText : Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        color: isDark ? AppColors.darkSurface : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: isDark ? 0.25 : 0.35,
            ),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? AppColors.darkSurfaceAlt
            : scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: focusedFieldBorder,
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.secondaryContainer,
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        labelStyle: TextStyle(
          color: scheme.onSecondaryContainer,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
      ),
      dividerTheme: DividerThemeData(
        space: 1,
        thickness: 1,
        color: scheme.outlineVariant.withValues(alpha: 0.4),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
