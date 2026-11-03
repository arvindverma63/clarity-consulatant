import 'package:flutter_test/flutter_test.dart';
import 'package:clarity_consultant_app/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ClarityApp());
    expect(find.byType(ClarityApp), findsOneWidget);
  });
}
