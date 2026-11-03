import 'package:flutter/material.dart';
import '../features/authentication/presentation/auth_gate.dart';
import 'theme/app_theme.dart';

class ConnectCareApp extends StatelessWidget {
  const ConnectCareApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: AppTheme.themeMode,
        builder: (context, themeMode, _) => MaterialApp(
          title: 'ConnectCare',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: const AuthGate(),
        ),
      );
}
