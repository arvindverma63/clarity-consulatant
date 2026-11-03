import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';

class ConnectCareApp extends StatelessWidget {
  const ConnectCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeMode,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'ConnectCare',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: const OnboardingScreen(),
        );
      },
    );
  }
}
