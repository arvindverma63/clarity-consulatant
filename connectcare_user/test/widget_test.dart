import 'package:flutter_test/flutter_test.dart';
import 'package:connectcare_user/main.dart';

void main() {
  testWidgets('Splash screen loads ConnectCare branding', (WidgetTester tester) async {
    await tester.pumpWidget(const ConnectCareUserApp());

    // Verify ConnectCare branding renders on Splash Screen
    expect(find.text('ConnectCare'), findsOneWidget);
    expect(find.text('Care. Connect. Grow.'), findsOneWidget);

    // Advance timer so pending 2.5s navigation timer completes cleanly
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });
}