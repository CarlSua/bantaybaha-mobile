import 'package:bantaybaha/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App loads and displays welcome text', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const BantayBahaApp());

    // Verify that the welcome text is shown.
    expect(find.text('Welcome to BantayBaha!'), findsOneWidget);
  });
}
