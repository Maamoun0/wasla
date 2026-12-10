import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';

/// ثيم التطبيق.
///
/// الخط: عيلة Cairo بتيجي من حزمة google_fonts مش من ملفات في assets، فمفيش
/// ملفات خط في الريبو. الحزمة بتنزّل الخط أول تشغيل وتخزّنه على الجهاز، وبعد
/// كده بيشتغل من غير إنترنت. لو أول تشغيل حصل أوفلاين، بنسيب خط النظام
/// كاحتياطي (Noto Naskh على أندرويد) فالعربي يفضل مقروء بدل ما يبان مربعات.
class AppTheme {
  AppTheme._();

  /// لو Cairo ما اتحمّلش (أول تشغيل أوفلاين) بنرجع لعيلة Cairo نفسها لو
  /// اتحمّلت، وبعدها لخط النظام (Noto Naskh على أندرويد) فالعربي يفضل مقروء.
  static const List<String> _fallback = <String>['Cairo', 'sans-serif'];

  /// لازم تتنادى مرة واحدة قبل runApp.
  static void configureFonts() {
    GoogleFonts.config.allowRuntimeFetching = true;
  }

  /// نمط Cairo مع الخط الاحتياطي، بيسيب كل باقي خصائص [style] زي ما هي.
  static TextStyle cairo([TextStyle? style]) => GoogleFonts.cairo(
        textStyle: style,
      ).copyWith(fontFamilyFallback: _fallback);

  // ── Light Theme ──────────────────────────────────────────────────
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: _lightColorScheme,
    scaffoldBackgroundColor: AppColors.neutral50,
    fontFamilyFallback: _fallback,

    // AppBar
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.neutral900,
      elevation: 0,
      scrolledUnderElevation: 1,
      shadowColor: AppColors.neutral200,
      centerTitle: true,
      titleTextStyle: cairo(const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: AppColors.neutral900,
      )),
      iconTheme: const IconThemeData(color: AppColors.neutral700),
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
        statusBarColor: Colors.transparent,
      ),
    ),

    // Card
    cardTheme: CardThemeData(
      color: AppColors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.neutral200, width: 1),
      ),
    ),

    // Elevated Button
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary600,
        foregroundColor: AppColors.white,
        elevation: 0,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: cairo(const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        )),
      ),
    ),

    // Outlined Button
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary600,
        side: const BorderSide(color: AppColors.primary600, width: 1.5),
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: cairo(const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        )),
      ),
    ),

    // Text Button
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary600,
        textStyle: cairo(const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        )),
      ),
    ),

    // Input Decoration
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.neutral50,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.neutral200, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.neutral200, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary600, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      hintStyle: cairo(const TextStyle(
        color: AppColors.neutral400,
        fontSize: 14,
      )),
      labelStyle: cairo(const TextStyle(
        color: AppColors.neutral600,
        fontSize: 14,
      )),
    ),

    // Bottom Navigation
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.white,
      selectedItemColor: AppColors.primary600,
      unselectedItemColor: AppColors.neutral400,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
      selectedLabelStyle: cairo(const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
      )),
      unselectedLabelStyle: cairo(const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
      )),
    ),

    // Chip
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.neutral100,
      labelStyle: cairo(const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.neutral700,
      )),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    ),

    // Divider
    dividerTheme: const DividerThemeData(
      color: AppColors.neutral100,
      thickness: 1,
      space: 0,
    ),

    // Tab Bar
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.primary600,
      unselectedLabelColor: AppColors.neutral500,
      indicatorColor: AppColors.primary600,
      indicatorSize: TabBarIndicatorSize.label,
      labelStyle: cairo(const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      )),
      unselectedLabelStyle: cairo(const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
      )),
    ),

    // Text Theme
    textTheme: _textTheme,
  );

  // ── Color Scheme ─────────────────────────────────────────────────
  static const ColorScheme _lightColorScheme = ColorScheme.light(
    primary:          AppColors.primary600,
    primaryContainer: AppColors.primary50,
    secondary:        AppColors.accent500,
    secondaryContainer: AppColors.accent50,
    surface:          AppColors.white,
    error:            AppColors.error,
    onPrimary:        AppColors.white,
    onSecondary:      AppColors.white,
    onSurface:        AppColors.neutral900,
    onError:          AppColors.white,
  );

  // ── Text Theme (Cairo) ───────────────────────────────────────────
  // نفس المقاسات والأوزان والألوان اللي كانت، بس العيلة بقت Cairo من
  // google_fonts بدل ما كانت بتشاور على family مش موجود في assets.
  static final TextTheme _textTheme = GoogleFonts.cairoTextTheme(
    const TextTheme(
      // Display
      displayLarge:  TextStyle(fontSize:52, fontWeight:FontWeight.w900, color:AppColors.neutral900, height:1.1),
      displayMedium: TextStyle(fontSize:40, fontWeight:FontWeight.w800, color:AppColors.neutral900, height:1.2),
      displaySmall:  TextStyle(fontSize:32, fontWeight:FontWeight.w800, color:AppColors.neutral900, height:1.2),
      // Headline
      headlineLarge: TextStyle(fontSize:28, fontWeight:FontWeight.w700, color:AppColors.neutral900, height:1.3),
      headlineMedium:TextStyle(fontSize:24, fontWeight:FontWeight.w700, color:AppColors.neutral900, height:1.3),
      headlineSmall: TextStyle(fontSize:20, fontWeight:FontWeight.w700, color:AppColors.neutral900, height:1.3),
      // Title
      titleLarge:    TextStyle(fontSize:18, fontWeight:FontWeight.w700, color:AppColors.neutral900, height:1.4),
      titleMedium:   TextStyle(fontSize:16, fontWeight:FontWeight.w600, color:AppColors.neutral900, height:1.4),
      titleSmall:    TextStyle(fontSize:14, fontWeight:FontWeight.w600, color:AppColors.neutral900, height:1.4),
      // Body
      bodyLarge:     TextStyle(fontSize:16, fontWeight:FontWeight.w400, color:AppColors.neutral700, height:1.7),
      bodyMedium:    TextStyle(fontSize:14, fontWeight:FontWeight.w400, color:AppColors.neutral700, height:1.7),
      bodySmall:     TextStyle(fontSize:12, fontWeight:FontWeight.w400, color:AppColors.neutral500, height:1.6),
      // Label
      labelLarge:    TextStyle(fontSize:14, fontWeight:FontWeight.w600, color:AppColors.neutral700, height:1.4),
      labelMedium:   TextStyle(fontSize:12, fontWeight:FontWeight.w600, color:AppColors.neutral600, height:1.4),
      labelSmall:    TextStyle(fontSize:11, fontWeight:FontWeight.w500, color:AppColors.neutral500, height:1.4),
    ),
  ).apply(fontFamilyFallback: _fallback);
}
