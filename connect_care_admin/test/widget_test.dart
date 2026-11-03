import 'package:flutter_test/flutter_test.dart';
import 'package:connect_care_admin/main.dart';

void main() {
  testWidgets('ConnectCare Admin app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const ConnectCareAdminApp(testMode: true));

    expect(find.text('ConnectCare Admin'), findsOneWidget);
  });
}
