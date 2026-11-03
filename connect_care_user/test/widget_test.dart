import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:connect_care_user/app/theme/app_theme.dart';
import 'package:connect_care_user/features/authentication/presentation/auth_gate.dart';
import 'package:connect_care_user/features/settings/presentation/settings_screen.dart';

void main() {
  testWidgets('ConnectCare onboarding screen loads for a signed-out user',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(restoreSession: () async => null),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to ConnectCare'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('Dark mode setting updates the shared app theme',
      (WidgetTester tester) async {
    AppTheme.themeMode.value = ThemeMode.light;

    await tester.pumpWidget(
      const MaterialApp(home: SettingsScreen()),
    );

    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();

    expect(AppTheme.themeMode.value, ThemeMode.dark);

    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();

    expect(AppTheme.themeMode.value, ThemeMode.light);
  });
}
