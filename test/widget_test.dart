// Basic smoke test to verify the app can be instantiated without errors.
//
// This test verifies that the SpendSmart app widget can be created.
// Full integration tests require Firebase and provider setup.

import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/main.dart';

void main() {
  testWidgets('SpendSmart app can be instantiated', (WidgetTester tester) async {
    // Verify the SpendSmart widget can be constructed without throwing
    expect(() => const SpendSmart(), returnsNormally);
  });
}
