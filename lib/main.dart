import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartpesa/core/services/notification_service.dart';
import 'package:smartpesa/core/providers/theme_provider.dart';
import 'package:smartpesa/features/main_scaffold.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notification service
  final notificationService = NotificationService();
  await notificationService.initialize();

  // Initialize SharedPreferences
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        notificationServiceProvider.overrideWithValue(notificationService),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MainApp(),
    ),
  );
}

class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeSettings = ref.watch(themeSettingsProvider);

    return MaterialApp(
      title: 'Smart Pesa',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: themeSettings.accentColor),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: themeSettings.accentColor,
              brightness: Brightness.dark,
            ).copyWith(
              surface: const Color(0xFF000000), // AMOLED true black
            ),
        scaffoldBackgroundColor: const Color(0xFF000000), // AMOLED true black
        useMaterial3: true,
      ),
      themeMode: themeSettings.themeMode,
      home: const MainScaffold(),
    );
  }
}
