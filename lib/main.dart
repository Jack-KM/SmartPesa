import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'core/providers/theme_provider.dart';
import 'core/widgets/auto_capture_initializer.dart';
import 'features/main/main_scaffold.dart';
import 'features/onboarding/presentation/pages/onboarding_page.dart';
import 'features/onboarding/presentation/pages/splash_screen.dart';
import 'shared/services/local_storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final prefs = await SharedPreferences.getInstance();
  final storage = LocalStorageService(prefs);
  final hasSeenOnboarding = storage.hasCompletedOnboarding;

  runApp(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      localStorageServiceProvider.overrideWithValue(storage),
    ],
    child: SmartPesaApp(hasSeenOnboarding: hasSeenOnboarding),
  ));
}

class SmartPesaApp extends ConsumerWidget {
  final bool hasSeenOnboarding;

  const SmartPesaApp({
    super.key,
    required this.hasSeenOnboarding,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeSettings = ref.watch(themeSettingsProvider);

    return AutoCaptureInitializer(
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(themeSettings.accentColor),
        darkTheme: AppTheme.dark(themeSettings.accentColor),
        themeMode: themeSettings.themeMode,
        initialRoute: '/splash',
        routes: {
          '/splash': (_) => SplashScreen(
                nextRoute: hasSeenOnboarding ? '/dashboard' : '/onboarding',
              ),
          '/onboarding': (_) => const OnboardingPage(),
          '/dashboard': (_) => const MainScaffold(),
        },
      ),
    );
  }
}
