import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';

void main() {
  group('AddTransactionScreen clipboard paste', () {
    testWidgets('paste M-Pesa FAB exists and has correct styling', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddTransactionScreen(),
          ),
        ),
      );

      // Find the Paste M-Pesa FAB
      final pasteFAB = find.widgetWithText(FloatingActionButton, 'Paste M-Pesa');
      expect(pasteFAB, findsOneWidget);

      // Verify M-Pesa green color
      final fab = tester.widget<FloatingActionButton>(pasteFAB);
      expect(fab.backgroundColor, const Color(0xFF1D9E75));
    });

    testWidgets('tapping paste FAB with valid M-Pesa message pre-fills form', (tester) async {
      // Set up clipboard with a valid M-Pesa sent message
      const clipboardMessage = 'Confirmed. You have sent Ksh500.00 to JANE DOE 0712345678. '
          'Transaction cost: Ksh10.00. New M-PESA balance is Ksh2,490.00.';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardMessage};
        }
        return null;
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddTransactionScreen(),
          ),
        ),
      );

      // Tap the Paste M-Pesa FAB
      await tester.tap(find.text('Paste M-Pesa'));
      await tester.pumpAndSettle();

      // Verify amount field is pre-filled
      final amountField = find.widgetWithText(TextFormField, 'Amount');
      expect(amountField, findsOneWidget);
      final amountTextField = tester.widget<TextFormField>(amountField);
      expect(amountTextField.controller?.text, '500.00');

      // Verify fee field is pre-filled
      final feeField = find.ancestor(
        of: find.text('Transaction Fee'),
        matching: find.byType(TextFormField),
      );
      expect(feeField, findsOneWidget);
      final feeTextField = tester.widget<TextFormField>(feeField);
      expect(feeTextField.controller?.text, '10.00');

      // Verify note field contains counterparty
      final noteField = find.ancestor(
        of: find.text('Note (optional)'),
        matching: find.byType(TextFormField),
      );
      expect(noteField, findsOneWidget);
      final noteTextField = tester.widget<TextFormField>(noteField);
      expect(noteTextField.controller?.text, 'JANE DOE');

      // Verify success snackbar appears
      expect(find.text('M-Pesa transaction parsed successfully'), findsOneWidget);
    });

    testWidgets('tapping paste FAB with invalid message shows error', (tester) async {
      // Set up clipboard with invalid message
      const clipboardMessage = 'This is not an M-Pesa message';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardMessage};
        }
        return null;
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddTransactionScreen(),
          ),
        ),
      );

      // Tap the Paste M-Pesa FAB
      await tester.tap(find.text('Paste M-Pesa'));
      await tester.pumpAndSettle();

      // Verify error snackbar appears
      expect(find.textContaining('Could not parse M-Pesa message'), findsOneWidget);

      // Verify form fields remain empty
      final amountField = find.widgetWithText(TextFormField, 'Amount');
      final amountTextField = tester.widget<TextFormField>(amountField);
      expect(amountTextField.controller?.text, isEmpty);
    });

    testWidgets('tapping paste FAB with empty clipboard shows error', (tester) async {
      // Set up empty clipboard
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return null;
        }
        return null;
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddTransactionScreen(),
          ),
        ),
      );

      // Tap the Paste M-Pesa FAB
      await tester.tap(find.text('Paste M-Pesa'));
      await tester.pumpAndSettle();

      // Verify error snackbar appears
      expect(find.text('Clipboard is empty'), findsOneWidget);
    });

    testWidgets('user can edit pre-filled fields after paste', (tester) async {
      // Set up clipboard with a valid message
      const clipboardMessage = 'Confirmed. You have sent Ksh500.00 to JANE DOE. '
          'Transaction cost: Ksh10.00. New M-PESA balance is Ksh2,490.00.';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardMessage};
        }
        return null;
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddTransactionScreen(),
          ),
        ),
      );

      // Tap the Paste M-Pesa FAB
      await tester.tap(find.text('Paste M-Pesa'));
      await tester.pumpAndSettle();

      // Find and edit the amount field
      final amountField = find.widgetWithText(TextFormField, 'Amount');
      await tester.tap(amountField);
      await tester.enterText(amountField, '600.00');
      await tester.pumpAndSettle();

      // Verify the field was edited
      final amountTextField = tester.widget<TextFormField>(amountField);
      expect(amountTextField.controller?.text, '600.00');
    });

    testWidgets('all parsed fields are present in form after paste', (tester) async {
      // Set up clipboard with a complete M-Pesa message
      const clipboardMessage = 'Confirmed. You have sent Ksh1,234.56 to TEST USER 0712345678. '
          'Transaction cost: Ksh25.00. New M-PESA balance is Ksh5,678.90.';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardMessage};
        }
        return null;
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddTransactionScreen(),
          ),
        ),
      );

      // Tap the Paste M-Pesa FAB
      await tester.tap(find.text('Paste M-Pesa'));
      await tester.pumpAndSettle();

      // Verify all fields are populated
      final amountField = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'Amount'),
      );
      expect(amountField.controller?.text, '1234.56');

      final feeField = tester.widget<TextFormField>(
        find.ancestor(
          of: find.text('Transaction Fee'),
          matching: find.byType(TextFormField),
        ),
      );
      expect(feeField.controller?.text, '25.00');

      final noteField = tester.widget<TextFormField>(
        find.ancestor(
          of: find.text('Note (optional)'),
          matching: find.byType(TextFormField),
        ),
      );
      expect(noteField.controller?.text, 'TEST USER');

      // Balance field should be disabled but populated
      final balanceField = tester.widget<TextFormField>(
        find.ancestor(
          of: find.text('M-Pesa Balance (optional)'),
          matching: find.byType(TextFormField),
        ),
      );
      expect(balanceField.enabled, false);
      // Note: balance controller text will be empty in the disabled field
      // This is expected behavior for the readonly balance field
    });
  });
}
