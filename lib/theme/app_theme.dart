import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Palette de référence d'EasyChat (alignée sur les maquettes HTML clair & sombre).
abstract final class AppColors {
  // Clair
  static const seed = Color(0xFF2451D6);
  static const primary = Color(0xFF2451D6);
  static const header = Color(0xFF2451D6);
  static const lightBackground = Color(0xFFF4F6FB);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE2E6EF);
  static const lightText = Color(0xFF111827);
  static const lightMuted = Color(0xFF4B5563);
  static const lightSoft = Color(0xFFDBE4FF);
  static const lightOnSoft = Color(0xFF1E3A8A);
  static const lightOnboardingCard = Color(0xFFEEF2FF);
  static const lightDotInactive = Color(0xFFCBD2E1);

  /// Vert des indicateurs « en ligne ».
  static const online = Color(0xFF22C55E);

  /// Rouge réservé au seul bouton Raccrocher / Refuser.
  static const hangUp = Color(0xFFC62828);

  // Sombre
  static const darkHeader = Color(0xFF0E0F12);
  static const darkCanvas = Color(0xFF17191D);
  static const darkSurface = Color(0xFF1F2228);
  static const darkSurfaceAlt = Color(0xFF1F2228);
  static const darkBorder = Color(0xFF343840);
  static const darkText = Color(0xFFF5F6F7);
  static const darkOnPrimary = Color(0xFF111216);
  static const darkMuted = Color(0xFFA9AEB8);
  static const darkSoft = Color(0xFF2C3038);
  static const darkDotInactive = Color(0xFF4A4F59);
}

/// Tokens dynamiques clair/sombre utilisés par les écrans pour rester fidèles
/// aux maquettes HTML sans dupliquer de codes hexadécimaux.
extension AppPaletteX on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get ecHeader => isDarkMode ? AppColors.darkHeader : AppColors.header;
  Color get ecHeaderFg => isDarkMode ? AppColors.darkText : Colors.white;
  Color get ecHeaderBackBorder =>
      isDarkMode ? AppColors.darkBorder : Colors.white;
  Color get ecCanvas =>
      isDarkMode ? AppColors.darkCanvas : AppColors.lightBackground;
  Color get ecSurface =>
      isDarkMode ? AppColors.darkSurface : AppColors.lightCard;
  Color get ecBorder =>
      isDarkMode ? AppColors.darkBorder : AppColors.lightBorder;
  Color get ecText => isDarkMode ? AppColors.darkText : AppColors.lightText;
  Color get ecMuted => isDarkMode ? AppColors.darkMuted : AppColors.lightMuted;
  Color get ecSoft => isDarkMode ? AppColors.darkSoft : AppColors.lightSoft;
  Color get ecOnSoft => isDarkMode ? AppColors.darkText : AppColors.lightOnSoft;
  Color get ecPrimary => isDarkMode ? AppColors.darkText : AppColors.primary;
  Color get ecOnPrimary => isDarkMode ? AppColors.darkOnPrimary : Colors.white;
  Color get ecOnboardingBg =>
      isDarkMode ? AppColors.darkHeader : AppColors.lightCard;
  Color get ecOnboardingCard =>
      isDarkMode ? AppColors.darkCanvas : AppColors.lightOnboardingCard;
  Color get ecDotInactive =>
      isDarkMode ? AppColors.darkDotInactive : AppColors.lightDotInactive;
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
            primary: AppColors.darkText,
            onPrimary: AppColors.darkOnPrimary,
            primaryContainer: AppColors.darkSoft,
            onPrimaryContainer: AppColors.darkText,
            secondary: AppColors.darkText,
            onSecondary: AppColors.darkOnPrimary,
            secondaryContainer: AppColors.darkSoft,
            onSecondaryContainer: AppColors.darkText,
            tertiary: AppColors.darkText,
            onTertiary: AppColors.darkOnPrimary,
            tertiaryContainer: AppColors.darkSoft,
            onTertiaryContainer: AppColors.darkText,
            error: AppColors.hangUp,
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFF3A2022),
            onErrorContainer: Color(0xFFFFB4AB),
            surface: AppColors.darkSurface,
            onSurface: AppColors.darkText,
            surfaceContainerLowest: AppColors.darkCanvas,
            surfaceContainerLow: AppColors.darkSurface,
            surfaceContainer: AppColors.darkSurface,
            surfaceContainerHigh: AppColors.darkSurfaceAlt,
            surfaceContainerHighest: AppColors.darkSoft,
            onSurfaceVariant: AppColors.darkMuted,
            outline: AppColors.darkBorder,
            outlineVariant: AppColors.darkBorder,
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: AppColors.darkText,
            onInverseSurface: AppColors.darkOnPrimary,
            inversePrimary: AppColors.darkOnPrimary,
          )
        : const ColorScheme(
            brightness: Brightness.light,
            primary: AppColors.primary,
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: AppColors.lightSoft,
            onPrimaryContainer: AppColors.lightOnSoft,
            secondary: AppColors.primary,
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: AppColors.lightSoft,
            onSecondaryContainer: AppColors.lightOnSoft,
            tertiary: AppColors.primary,
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: AppColors.lightOnboardingCard,
            onTertiaryContainer: AppColors.lightOnSoft,
            error: AppColors.hangUp,
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFFFE7E5),
            onErrorContainer: Color(0xFF8A1C16),
            surface: AppColors.lightCard,
            onSurface: AppColors.lightText,
            surfaceContainerLowest: AppColors.lightBackground,
            surfaceContainerLow: AppColors.lightCard,
            surfaceContainer: AppColors.lightCard,
            surfaceContainerHigh: AppColors.lightCard,
            surfaceContainerHighest: AppColors.lightSoft,
            onSurfaceVariant: AppColors.lightMuted,
            outline: AppColors.lightBorder,
            outlineVariant: AppColors.lightBorder,
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: AppColors.lightText,
            onInverseSurface: Color(0xFFFFFFFF),
            inversePrimary: AppColors.lightSoft,
          );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      borderSide: BorderSide(
        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
      ),
    );

    final focusedFieldBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      borderSide: BorderSide(color: scheme.primary, width: 2),
    );

    return base.copyWith(
      scaffoldBackgroundColor: isDark
          ? AppColors.darkCanvas
          : AppColors.lightBackground,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      canvasColor: isDark ? AppColors.darkCanvas : AppColors.lightBackground,
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: scheme.onSurface,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: scheme.onSurface,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: scheme.onSurface,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          fontSize: 15,
          height: 1.4,
          color: scheme.onSurface,
        ),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          fontSize: 13,
          height: 1.4,
          color: scheme.onSurfaceVariant,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isDark ? AppColors.darkHeader : AppColors.header,
        foregroundColor: isDark ? AppColors.darkText : Colors.white,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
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
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkSurface : AppColors.lightCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        hintStyle: TextStyle(
          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
          fontSize: 15,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: focusedFieldBorder,
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightCard,
          foregroundColor: isDark ? AppColors.darkText : AppColors.lightText,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightCard,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightCard,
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
        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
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
