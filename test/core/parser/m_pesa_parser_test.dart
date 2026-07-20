import 'package:flutter_test/flutter_test.dart';
import 'package:smartpesa/core/parser/m_pesa_parser.dart';
import 'package:smartpesa/data/models/transaction_type.dart';

void main() {
  group('MPesaParser', () {
    group('Input Validation', () {
      test('should fail on empty string', () {
        final result = MPesaParser.parse('');
        expect(result.success, isFalse);
        expect(result.errorMessage, contains('Empty'));
      });

      test('should fail on whitespace-only string', () {
        final result = MPesaParser.parse('   \n\t  ');
        expect(result.success, isFalse);
      });

      test('should fail on non-M-Pesa message', () {
        final result = MPesaParser.parse('Hello, this is a regular text message');
        expect(result.success, isFalse);
      });
    });

    group('Send Money', () {
      test('long form', () {
        const message =
            'UG9QXAXODW Confirmed. Ksh50.00 sent to TORY  RUKWARO 0758625343 on '
            '9/7/26 at 2:33 PM. New M-PESA balance is Ksh0.00. Transaction cost, '
            'Ksh0.00.  Amount you can transact within the day is 499,950.00. '
            'Download My OneApp on https://saf.cx/lPKcC';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.sendMoney));
        expect(t.amount, equals(50.00));
        expect(t.fee, equals(0.00));
        expect(t.balance, equals(0.00));
        expect(t.counterparty, equals('TORY RUKWARO'));
        expect(t.phoneNumber, equals('0758625343'));
        expect(t.confirmationCode, equals('UG9QXAXODW'));
        expect(t.dailyLimitRemaining, equals(499950.00));
        expect(t.isFulizaTransaction, isFalse);
      });

      test('short form (My OneApp)', () {
        const message =
            'UG9QXAXODW Confirmed. KSH.50 sent to TORY RUKWARO, 0758***343 via '
            'My OneApp on 9th Jul 2026 at 2:33 pm.';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.sendMoney));
        expect(t.amount, equals(50.00));
        expect(t.counterparty, equals('TORY RUKWARO'));
        expect(t.phoneNumber, equals('0758***343'));
        expect(t.balance, isNull);
      });
    });

    group('Fuliza', () {
      test('draw (triggered to finance a transaction)', () {
        const message =
            'UG9QXAXODW Confirmed. Fuliza M-PESA amount is Ksh 50.00. Access Fee '
            'charged Ksh 0.50. Total Fuliza M-PESA outstanding amount is Ksh710.32 '
            'due on 06/08/26. To check daily charges, Dial *334#OK Select Query Charges';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.fulizaDraw));
        expect(t.amount, equals(50.00));
        expect(t.fee, equals(0.50));
        expect(t.fulizaAmount, equals(50.00));
        expect(t.fulizaOutstanding, equals(710.32));
        expect(t.isFulizaTransaction, isTrue);
        expect(t.balance, isNull);
      });

      test('draw financing a paybill', () {
        const message =
            'UGAQXB3O0M Confirmed. Fuliza M-PESA amount is Ksh 70.00. Access Fee '
            'charged Ksh 0.70. Total Fuliza M-PESA outstanding amount is Ksh781.02 '
            'due on 06/08/26. To check daily charges, Dial *334#OK Select Query Charges';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.fulizaDraw));
        expect(t.amount, equals(70.00));
        expect(t.fee, equals(0.70));
        expect(t.fulizaOutstanding, equals(781.02));
      });

      test('draw financing an equity paybill', () {
        const message =
            'UG7QXAORJU Confirmed. Fuliza M-PESA amount is Ksh 452.28. Access Fee '
            'charged Ksh 4.53. Total Fuliza M-PESA outstanding amount is Ksh456.81 '
            'due on 06/08/26. To check daily charges, Dial *334#OK Select Query Charges';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.fulizaDraw));
        expect(t.amount, equals(452.28));
        expect(t.fulizaOutstanding, equals(456.81));
      });

      test('repayment', () {
        const message =
            'UGAQXB485T\n Confirmed. Ksh 781.02 from your M-PESA has been used to '
            'fully pay your outstanding Fuliza M-PESA. Available Fuliza M-PESA limit '
            'is Ksh 800.00. Your M-PESA balance is 1218.98.';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.fulizaRepayment));
        expect(t.amount, equals(781.02));
        expect(t.fulizaLimit, equals(800.00));
        expect(t.balance, equals(1218.98));
        expect(t.confirmationCode, equals('UGAQXB485T'));
      });
    });

    group('Paybill', () {
      test('standard paybill with account', () {
        const message =
            'UGAQXB3O0M Confirmed. Ksh70.00 sent to CASCADE INDUSTRIES LTD for '
            'account 254715485059 on 10/7/26 at 8:14 PM New M-PESA balance is '
            'Ksh0.00. Transaction cost, Ksh0.00.Amount you can transact within the '
            'day is 499,930.00. Download My OneApp on https://saf.cx/kWQpy';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.payBill));
        expect(t.amount, equals(70.00));
        expect(t.counterparty, equals('CASCADE INDUSTRIES LTD'));
        expect(t.accountNumber, equals('254715485059'));
        expect(t.balance, equals(0.00));
      });

      test('equity paybill account', () {
        const message =
            'UG7QXAORJU Confirmed. Ksh12,020.00 sent to Equity Paybill Account for '
            'account 497456#Loresho_44 on 7/7/26 at 11:59 AM New M-PESA balance is '
            'Ksh0.00. Transaction cost, Ksh57.00.Amount you can transact within the '
            'day is 487,880.00. Download My OneApp on https://saf.cx/kWQpy';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.payBill));
        expect(t.amount, equals(12020.00));
        expect(t.counterparty, equals('Equity Paybill Account'));
        expect(t.accountNumber, equals('497456#Loresho_44'));
        expect(t.fee, equals(57.00));
        expect(t.dailyLimitRemaining, equals(487880.00));
      });

      test('token (KPLC) paybill', () {
        const message =
            'UGCQXB8NY4 Confirmed. Ksh100.00 sent to KPLC PREPAID for account '
            '37221513775 on 12/7/26 at 6:10 AM New M-PESA balance is Ksh668.98. '
            'Transaction cost, Ksh0.00.Amount you can transact within the day is '
            '499,900.00. Download My OneApp on https://saf.cx/kWQpy';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.payBill));
        expect(t.amount, equals(100.00));
        expect(t.counterparty, equals('KPLC PREPAID'));
        expect(t.accountNumber, equals('37221513775'));
        expect(t.balance, equals(668.98));
      });
    });

    group('Deposit', () {
      test('agent deposit (long form)', () {
        const message =
            'UG7QXAOQ2F Confirmed. On 7/7/26 at 11:57 AM Give Ksh12,000.00 cash to '
            'Unipros Agriculture & logistics ltd Agape Mpesa Pipeline New M-PESA '
            'balance is Ksh12,000.00. You can now access M-PESA via *334#';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.agentDeposit));
        expect(t.amount, equals(12000.00));
        expect(
          t.counterparty,
          equals('Unipros Agriculture & logistics ltd Agape Mpesa Pipeline'),
        );
        expect(t.balance, equals(12000.00));
      });

      test('agent deposit (short form)', () {
        const message =
            'UG7QXAOQ2F Confirmed. KSH.12000 paid to Unipros Pipeline, 3000431 via '
            'My OneApp on 7th Jul 2026 at 11:57 am.';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.agentDeposit));
        expect(t.amount, equals(12000.00));
        expect(t.counterparty, equals('Unipros Pipeline'));
        expect(t.tillNumber, equals('3000431'));
      });
    });

    group('Withdrawal', () {
      test('agent withdrawal (long form)', () {
        const message =
            'UFUQ9XR7N Confirmed.on 30/6/26 at 7:45 PMWithdraw Ksh18,310.00 from '
            '3000431 - Unipros Agriculture & logistics ltd Agape Mpesa Pipeline '
            'New M-PESA balance is Ksh574.15. Transaction cost, Ksh185.00. Amount '
            'you can transact within the day is 461,699.00. Get a Lipa Na M-PESA '
            'Till online: https://m-pesaforbusiness.co.ke/';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.agentWithdrawal));
        expect(t.amount, equals(18310.00));
        expect(t.fee, equals(185.00));
        expect(t.balance, equals(574.15));
        expect(t.tillNumber, equals('3000431'));
        expect(t.counterparty, contains('Unipros'));
        expect(t.dailyLimitRemaining, equals(461699.00));
      });
    });

    group('Airtime', () {
      test('airtime purchase', () {
        const message =
            'UGDQXBD7HR confirmed.You bought Ksh5.00 of airtime on 13/7/26 at 10:40 '
            'AM.New M-PESA balance is Ksh483.98. Transaction cost, Ksh0.00. Amount '
            'you can transact within the day is 499,965.00. Download My OneApp on '
            'https://saf.cx/3wAmy';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.airtimePurchase));
        expect(t.amount, equals(5.00));
        expect(t.balance, equals(483.98));
        expect(t.fee, equals(0.00));
        expect(t.confirmationCode, equals('UGDQXBD7HR'));
      });
    });

    group('Buy Goods', () {
      test('buy goods with merchant name', () {
        const message =
            'UGJQX06L8X Confirmed. Ksh20.00 paid to DORCAS WANJIKU GATHINJI. on '
            '19/7/26 at 8:11 PM.New M-PESA balance is Ksh337.49. Transaction cost, '
            'Ksh0.00. Amount you can transact within the day is 499,980.00. Download '
            'My OneApp on https://saf.cx/lPKcC';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.buyGoods));
        expect(t.amount, equals(20.00));
        expect(t.fee, equals(0.00));
        expect(t.balance, equals(337.49));
        expect(t.counterparty, equals('DORCAS WANJIKU GATHINJI'));
        expect(t.confirmationCode, equals('UGJQX06L8X'));
        expect(t.dailyLimitRemaining, equals(499980.00));
      });
    });

    group('Receive Money', () {
      test('received from a person', () {
        const message =
            'UGA3EBC8UB Confirmed.You have received Ksh2,000.00 from BRIAN  MBOGO '
            'on 10/7/26 at 11:08 PM  New M-PESA balance is Ksh2,000.00.';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.receiveMoney));
        expect(t.amount, equals(2000.00));
        expect(t.fee, equals(0.00));
        expect(t.balance, equals(2000.00));
        expect(t.counterparty, equals('BRIAN MBOGO'));
        expect(t.confirmationCode, equals('UGA3EBC8UB'));
      });

      test('received from a person with masked phone', () {
        const message =
            'UG469A4L80 Confirmed.You have received Ksh200.00 from hermela  abebe '
            '0725***211 on 4/7/26 at 5:48 PM  New M-PESA balance is Ksh1,095.06. '
            'Download My OneApp on https://saf.cx/lPKcC';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.receiveMoney));
        expect(t.amount, equals(200.00));
        expect(t.balance, equals(1095.06));
        expect(t.counterparty, equals('hermela abebe 0725***211'));
        expect(t.confirmationCode, equals('UG469A4L80'));
      });

      test('received from a bank/merchant account', () {
        const message =
            'UFLQX8TIEO Confirmed.You have received Ksh100.00 from Equity Bulk '
            'Account 300600 on 21/6/26 at 8:23 AM New M-PESA balance is '
            'Ksh1,214.65.  Separate personal and business funds through Pochi la '
            'Biashara on *334#.';

        final t = MPesaParser.parse(message).transaction!;
        expect(t.type, equals(TransactionType.receiveMoney));
        expect(t.amount, equals(100.00));
        expect(t.balance, equals(1214.65));
        expect(t.counterparty, equals('Equity Bulk Account 300600'));
        expect(t.confirmationCode, equals('UFLQX8TIEO'));
      });
    });
  });
}
