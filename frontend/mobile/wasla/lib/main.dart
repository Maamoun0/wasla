import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Cairo Font (google_fonts runtime fetching) ──────────────────
  // الخط بيتحمّل من google_fonts أول مرة ويتخزّن على الجهاز، فمفيش ملفات
  // خط في assets. لو أول تشغيل أوفلاين، الثيم بيرجع لخط النظام.
  AppTheme.configureFonts();

  // ── Status Bar Style ──────────────────────────────────────────
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // ── Portrait Only ─────────────────────────────────────────────
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // ── Arabic relative time ──────────────────────────────────────
  // شاشة تفاصيل الإعلان بتنادي timeago.format(locale: 'ar'). اللغة كانت
  // مش مسجّلة، وtimeago بيرمي exception لو اللغة مش موجودة، فالشاشة كانت
  // بتقع على حالة الخطأ مع كل إعلان ليه تاريخ.
  timeago.setLocaleMessages('ar', timeago.ArMessages());

  // ── Supabase ──────────────────────────────────────────────────
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
    debug: false,
  );

  runApp(
    const ProviderScope(
      child: WaslaApp(),
    ),
  );
}

// ── Supabase Client Shortcut ──────────────────────────────────
final supabase = Supabase.instance.client;

class WaslaApp extends ConsumerWidget {
  const WaslaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,

      // ── Theme ───────────────────────────────────────────────
      theme: AppTheme.light,
      themeMode: ThemeMode.light,

      // ── Router ──────────────────────────────────────────────
      routerConfig: router,

      // ── RTL ─────────────────────────────────────────────────
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
