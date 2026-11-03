
import 'package:flutter_test/flutter_test.dart';
import 'package:connect_care_user/app/app.dart';

void main() {
  testWidgets('ConnectCare onboarding screen loads', (WidgetTester tester) async {
    await tester.pumpWidget(const ConnectCareApp());

    expect(find.text('Welcome to ConnectCare'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}
