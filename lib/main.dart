import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'services/reminder_repository.dart';

abstract final class AppColors {
  static const softPink = Color(0xFFFFD6E8);
  static const softPinkDeep = Color(0xFFE8A8C4);
  static const pistachio = Color(0xFF9ECB84);
  static const pistachioDeep = Color(0xFF6FA85A);
  static const surface = Color(0xFFFFF8FA);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  await ReminderRepository.instance.load();
  runApp(const ReminderApp());
}

class ReminderApp extends StatefulWidget {
  const ReminderApp({super.key});

  @override
  State<ReminderApp> createState() => _ReminderAppState();
}

class _ReminderAppState extends State<ReminderApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.requestAndroidPermissions();
      await NotificationService.rescheduleFutureReminders(
        ReminderRepository.instance.reminders,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Напоминания',
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: const ColorScheme.light(
          primary: AppColors.pistachio,
          onPrimary: Color(0xFF1F3318),
          primaryContainer: AppColors.softPink,
          onPrimaryContainer: Color(0xFF4A3040),
          secondary: AppColors.softPinkDeep,
          onSecondary: Color(0xFF3D2835),
          secondaryContainer: Color(0xFFE8F5E0),
          onSecondaryContainer: Color(0xFF2A4022),
          tertiary: AppColors.softPink,
          surface: AppColors.surface,
          onSurface: Color(0xFF3A3238),
          onSurfaceVariant: Color(0xFF6B5E66),
          outline: Color(0xFFD4B8C4),
          surfaceContainerHighest: Color(0xFFFFEEF4),
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.softPink,
          foregroundColor: AppColors.pistachioDeep,
          elevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.pistachio,
          foregroundColor: Color(0xFF1F3318),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.pistachio,
            foregroundColor: const Color(0xFF1F3318),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
