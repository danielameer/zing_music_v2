import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:provider/provider.dart';

import 'database/database_helper.dart';
import 'music_controller.dart';
import 'screens/splash_screen.dart';
import 'services/zing_audio_handler.dart';
import 'theme/spotify_theme.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.dark);
final ValueNotifier<Color> accentColorNotifier =
    ValueNotifier(const Color(0xFF1DB954));

const Map<String, Color> accentColors = {
  'Green': Color(0xFF1DB954),
  'Purple': Color(0xFF9B5DE5),
  'Blue': Color(0xFF3A86FF),
  'Teal': Color(0xFF2EC4B6),
  'Pink': Color(0xFFFF5D8F),
  'Amber': Color(0xFFFFB703),
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Android needs a foreground media service to keep audio alive when the
  // activity is backgrounded or the screen is locked. Windows keeps using its
  // regular AudioPlayer and continues playback while the desktop app is open.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await ZingAudioHandler.initialize();
    } catch (error) {
      debugPrint('BACKGROUND AUDIO SERVICE INIT ERROR: $error');
    }
  }

  // Initialize SQLite FFI before the first database call on desktop.
  // Android continues using the native sqflite implementation.
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  try {
    final profile = await DatabaseHelper.instance.getUserProfile();
    final savedAccent = profile?['accent_color']?.toString() ?? 'Green';
    accentColorNotifier.value = accentColors[savedAccent] ?? accentColors['Green']!;

    final savedMode = await DatabaseHelper.instance.getThemeMode();
    themeNotifier.value = savedMode == 'light' ? ThemeMode.light : ThemeMode.dark;
  } catch (e) {
    debugPrint('APP PREFERENCE LOAD ERROR: $e');
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => MusicController(),
      child: const ZingMusicApp(),
    ),
  );
}

class ZingMusicApp extends StatelessWidget {
  const ZingMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        return ValueListenableBuilder<Color>(
          valueListenable: accentColorNotifier,
          builder: (context, accent, _) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Zing Music',
              theme: AppTheme.lightThemeFor(accent),
              darkTheme: AppTheme.darkThemeFor(accent),
              themeMode: mode,
              home: const SplashScreen(),
            );
          },
        );
      },
    );
  }
}
