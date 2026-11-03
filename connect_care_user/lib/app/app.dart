import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';

class ConnectCareApp extends StatelessWidget {
  const ConnectCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ConnectCare',
      debugShowCheckedModeBanner: false,

      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,

      home: const OnboardingScreen(),
    );
  }
}
