// Basic smoke test for SGMS app.
//
// Verifies the app widget can be instantiated and renders without errors.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_garbage_management/main.dart';

void main() {
  testWidgets('SGMSApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: SGMSApp()),
    );

    // Verify splash screen appears initially
    expect(find.text('Smart Garbage Management'), findsOneWidget);
  });
}
