import 'package:flutter_test/flutter_test.dart';
import 'package:connect_care_employee/main.dart';

void main() {
  testWidgets('ConnectCare Employee app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const ConnectCareEmployeeApp(testMode: true));

    expect(find.text('ConnectCare Employee'), findsOneWidget);
  });
}
