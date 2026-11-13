import 'package:flutter_test/flutter_test.dart';
import 'package:connectcare_employee/main.dart';

void main() {
  testWidgets('ConnectCare Partner smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ConnectCareEmployeeApp());
    expect(find.text('ConnectCare Partner'), findsOneWidget);
  });
}