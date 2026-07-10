import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/views/home/widgets/transaction_selector_sheet.dart';

void main() {
  Widget buildTestWidget() {
    return ProviderScope(
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        builder: (context, _) => MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: const TransactionSelectorSheet(),
            ),
          ),
        ),
      ),
    );
  }

  group('TransactionSelectorSheet', () {
    testWidgets('displays all three transaction options', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Transfer'), findsOneWidget);
      expect(find.text('Income'), findsOneWidget);
      expect(find.text('Expense'), findsOneWidget);
    });

    testWidgets('displays correct subtitles for each option', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('Move money between debit accounts'), findsOneWidget);
      expect(find.text('Record new money coming in'), findsOneWidget);
      expect(find.text('Log spending from a wallet or card'), findsOneWidget);
    });

    testWidgets('displays "New Transaction" title', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('New Transaction'), findsOneWidget);
    });
  });
}
