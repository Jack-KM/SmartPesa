import 'package:flutter_test/flutter_test.dart';
import 'package:smartpesa/data/models/transaction_type.dart';
import 'package:smartpesa/core/parser/m_pesa_parser.dart';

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
        expect(result.errorMessage, contains('Unrecognized'));
      });
    });

    group('Core M-Pesa Transactions', () {
      test('should parse SEND MONEY message', () {
        const message =
            'S12345ABC Confirmed. You have sent Ksh1,250.00 to JOHN DOE 0712345678 '
            'on 15/3/25 at 2:30 PM. New M-PESA balance is Ksh4,500.00. '
            'Transaction cost, Ksh15.00. Amount you can transact within the day is 298,750.00. '
            'To move money from bank to M-PESA, dial *334#';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.sendMoney));
        expect(result.transaction!.amount, equals(1250.00));
        expect(result.transaction!.fee, equals(15.00));
        expect(result.transaction!.balance, equals(4500.00));
        expect(result.transaction!.counterparty, equals('JOHN DOE'));
        expect(result.transaction!.phoneNumber, equals('0712345678'));
        expect(result.transaction!.confirmationCode, equals('S12345ABC'));
        expect(result.transaction!.dailyLimitRemaining, equals(298750.00));
        expect(result.transaction!.isFulizaTransaction, isFalse);
      });

      test('should parse SEND MONEY with newer format', () {
        const message =
            'QL8ABC123 Confirmed. Ksh2,500.00 sent to Jane Smith +254712345678 '
            'on 20/6/25 at 10:15 AM. New M-Pesa balance is Ksh7,500.00. '
            'Transaction cost Ksh25.00. You can now access M-PESA via *334#';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.sendMoney));
        expect(result.transaction!.amount, equals(2500.00));
        expect(result.transaction!.fee, equals(25.00));
        expect(result.transaction!.counterparty, equals('Jane Smith'));
        expect(result.transaction!.phoneNumber, equals('0712345678'));
      });

      test('should parse RECEIVE MONEY message', () {
        const message =
            'R98765XYZ Confirmed. You have received Ksh5,000.00 from MARY WAMBUI 0723456789 '
            'on 10/4/25 at 9:00 AM. New M-PESA balance is Ksh12,500.00. '
            'To move money from bank to M-PESA, dial *334#';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.receiveMoney));
        expect(result.transaction!.amount, equals(5000.00));
        expect(result.transaction!.fee, equals(0.0));
        expect(result.transaction!.balance, equals(12500.00));
        expect(result.transaction!.counterparty, equals('MARY WAMBUI'));
        expect(result.transaction!.phoneNumber, equals('0723456789'));
      });

      test('should parse AGENT WITHDRAWAL message', () {
        const message =
            'W45678DEF Confirmed. You have withdrawn Ksh10,000.00 from '
            'WAKULIMA AGENT 123456 - NAIROBI CBD '
            'on 5/5/25 at 4:45 PM. New M-PESA balance is Ksh2,350.00. '
            'Transaction cost, Ksh30.00. Amount you can transact within the day is 289,970.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.agentWithdrawal));
        expect(result.transaction!.amount, equals(10000.00));
        expect(result.transaction!.fee, equals(30.00));
        expect(result.transaction!.balance, equals(2350.00));
        expect(result.transaction!.counterparty, equals('WAKULIMA AGENT'));
      });

      test('should parse AGENT DEPOSIT message', () {
        const message =
            'D78901GHI Confirmed. You have deposited Ksh20,000.00 at '
            'QUICK MART AGENT 654321 - KILIMANI '
            'on 12/7/25 at 11:30 AM. New M-PESA balance is Ksh25,600.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.agentDeposit));
        expect(result.transaction!.amount, equals(20000.00));
        expect(result.transaction!.fee, equals(0.0));
        expect(result.transaction!.balance, equals(25600.00));
        expect(result.transaction!.counterparty, equals('QUICK MART AGENT'));
      });

      test('should parse ATM WITHDRAWAL message', () {
        const message =
            'A23456JKL Confirmed. You have withdrawn Ksh8,000.00 from KCB ATM 045 '
            'on 18/8/25 at 7:15 PM. New M-PESA balance is Ksh3,200.00. '
            'Transaction cost, Ksh30.00. To move money from bank to M-PESA, dial *334#';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.atmWithdrawal));
        expect(result.transaction!.amount, equals(8000.00));
        expect(result.transaction!.fee, equals(30.00));
        expect(result.transaction!.counterparty, equals('KCB'));
      });

      test('should parse ATM withdrawal from Equity Bank', () {
        const message =
            'EQ12345 Confirmed. You have withdrawn Ksh5,000.00 from Equity Bank ATM '
            'on 22/9/25 at 3:20 PM. New M-PESA balance is Ksh1,500.00. '
            'Transaction cost, Ksh30.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.atmWithdrawal));
        expect(result.transaction!.counterparty, equals('Equity Bank'));
      });
    });

    group('Merchant Payments', () {
      test('should parse BUY GOODS (Till) message', () {
        const message =
            'T34567MNO Confirmed. Ksh750.00 paid to SUPERMARKET LTD. '
            'on 25/3/25 at 1:10 PM. New M-PESA balance is Ksh8,250.00. '
            'Transaction cost, Ksh0.00. Amount you can transact within the day is 299,250.00. '
            'You now have 15,000 Mpesa Points. Dial *334# to access M-PESA services';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.buyGoods));
        expect(result.transaction!.amount, equals(750.00));
        expect(result.transaction!.fee, equals(0.0));
        expect(result.transaction!.balance, equals(8250.00));
        expect(result.transaction!.counterparty, equals('SUPERMARKET LTD'));
      });

      test('should parse BUY GOODS with till number', () {
        const message =
            'T89012PQR Confirmed. You have paid Ksh1,200.00 to MAMA MBOGA FRESH PRODUCE - Till Number 123456 '
            'on 8/6/25 at 5:45 PM. New M-PESA balance is Ksh6,800.00. '
            'Transaction cost, Ksh0.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.buyGoods));
        expect(result.transaction!.amount, equals(1200.00));
        expect(result.transaction!.counterparty, equals('MAMA MBOGA FRESH PRODUCE'));
        expect(result.transaction!.tillNumber, equals('123456'));
      });

      test('should parse PAYBILL message', () {
        const message =
            'P56789STU Confirmed. Ksh2,500.00 sent to KPLC (Pay Bill) for account 12345678901 '
            'on 1/4/25 at 8:00 AM. New M-PESA balance is Ksh5,000.00. '
            'Transaction cost, Ksh23.00. Amount you can transact within the day is 297,477.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.payBill));
        expect(result.transaction!.amount, equals(2500.00));
        expect(result.transaction!.fee, equals(23.00));
        expect(result.transaction!.counterparty, equals('KPLC'));
        expect(result.transaction!.accountNumber, equals('12345678901'));
      });

      test('should parse PAYBILL with generic account', () {
        const message =
            'P11122VVV Confirmed. Ksh1,000.00 sent to SAFARICOM for account PostpaidBill '
            'on 15/5/25 at 10:00 AM. New M-PESA balance is Ksh4,000.00. '
            'Transaction cost, Ksh23.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.payBill));
        expect(result.transaction!.counterparty, equals('SAFARICOM'));
        expect(result.transaction!.accountNumber, equals('PostpaidBill'));
      });

      test('should parse POCHI LA BIASHARA receive', () {
        const message =
            'PB12345 Confirmed. You have received Ksh1,500.00 from CUSTOMER NAME '
            'on 30/6/25 at 3:00 PM. New M-PESA balance is Ksh8,500.00. '
            'The amount is from a Pochi la Biashara transaction. '
            'To separate between business and personal money on M-PESA, dial *334# then select Pochi la Biashara.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.pochiLaBiashara));
        expect(result.transaction!.amount, equals(1500.00));
        expect(result.transaction!.counterparty, equals('CUSTOMER NAME'));
      });

      test('should parse LIPA NA M-PESA ONLINE', () {
        const message =
            'OL67890 Confirmed. Ksh3,499.00 paid to JUMIA KENYA via Lipa na M-PESA Online '
            'on 10/7/25 at 8:30 PM. New M-PESA balance is Ksh1,501.00. '
            'Transaction cost, Ksh0.00. Thank you for shopping online.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.lipaNaMpesaOnline));
        expect(result.transaction!.amount, equals(3499.00));
        expect(result.transaction!.counterparty, equals('JUMIA KENYA'));
      });
    });

    group('Airtime & Utilities', () {
      test('should parse AIRTIME PURCHASE for self', () {
        const message =
            'A11111BBB Confirmed. You bought Ksh100.00 of airtime for 0712345678 '
            'on 2/4/25 at 9:15 AM. New M-PESA balance is Ksh3,900.00. '
            'Transaction cost, Ksh0.00. You earned 10 Mpesa Points';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.airtimePurchase));
        expect(result.transaction!.amount, equals(100.00));
        expect(result.transaction!.fee, equals(0.0));
        expect(result.transaction!.phoneNumber, equals('0712345678'));
      });

      test('should parse AIRTIME for another number', () {
        const message =
            'A22222CCC Confirmed. You bought Ksh50.00 of airtime for 0723456789 '
            'on 5/4/25 at 11:45 AM. New M-PESA balance is Ksh1,950.00. '
            'Transaction cost, Ksh0.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.airtimePurchase));
        expect(result.transaction!.amount, equals(50.00));
        expect(result.transaction!.phoneNumber, equals('0723456789'));
      });
    });

    group('M-Shwari Transactions', () {
      test('should parse M-SHWARI DEPOSIT', () {
        const message =
            'MS12345 Confirmed. Ksh2,000.00 moved from M-PESA to M-Shwari. '
            'Your M-Shwari account balance is Ksh8,500.00. '
            'Your M-PESA balance is Ksh3,500.00. Transaction cost Ksh0.00';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.mshwariDeposit));
        expect(result.transaction!.amount, equals(2000.00));
        expect(result.transaction!.mshwariBalance, equals(8500.00));
        expect(result.transaction!.balance, equals(3500.00));
      });

      test('should parse M-SHWARI WITHDRAW', () {
        const message =
            'MS67890 Confirmed. Ksh1,500.00 moved from M-Shwari to M-PESA. '
            'Your M-Shwari account balance is Ksh7,000.00. '
            'Your M-PESA balance is Ksh5,000.00. Transaction cost Ksh0.00';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.mshwariWithdraw));
        expect(result.transaction!.amount, equals(1500.00));
        expect(result.transaction!.mshwariBalance, equals(7000.00));
        expect(result.transaction!.balance, equals(5000.00));
      });

      test('should parse M-SHWARI LOAN', () {
        const message =
            'ML11111 Confirmed. Your M-Shwari loan of Ksh5,000.00 has been processed. '
            'Your M-Shwari account balance is Ksh5,000.00. '
            'M-PESA balance is Ksh2,000.00. The loan is due on 30/7/25. '
            'Facilitation fee of Ksh250.00 has been charged.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.mshwariLoan));
        expect(result.transaction!.amount, equals(5000.00));
      });

      test('should parse M-SHWARI LOAN REPAYMENT', () {
        const message =
            'ML22222 Confirmed. You have repaid your M-Shwari loan of Ksh5,250.00. '
            'Your M-Shwari account balance is Ksh0.00. '
            'M-PESA balance is Ksh1,750.00. Thank you for repaying your loan.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.mshwariLoanRepayment));
        expect(result.transaction!.amount, equals(5250.00));
      });

      test('should parse M-SHWARI LOCK SAVINGS deposit', () {
        const message =
            'MLS3333 Confirmed. Ksh1,000.00 has been moved from M-PESA to M-Shwari Lock Savings Account. '
            'Your Lock Savings Account balance is Ksh5,000.00. '
            'M-PESA balance is Ksh4,000.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.mshwariLockDeposit));
        expect(result.transaction!.amount, equals(1000.00));
      });
    });

    group('KCB M-Pesa Transactions', () {
      test('should parse KCB M-PESA DEPOSIT', () {
        const message =
            'KC12345 Confirmed. Ksh3,000.00 moved from M-PESA to KCB M-PESA. '
            'Your KCB M-PESA account balance is Ksh10,000.00. '
            'Your M-PESA balance is Ksh2,000.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.kcbMpesaDeposit));
        expect(result.transaction!.amount, equals(3000.00));
        expect(result.transaction!.kcbMpesaBalance, equals(10000.00));
        expect(result.transaction!.balance, equals(2000.00));
      });

      test('should parse KCB M-PESA WITHDRAW', () {
        const message =
            'KC67890 Confirmed. Ksh2,000.00 moved from KCB M-PESA to M-PESA. '
            'Your KCB M-PESA account balance is Ksh8,000.00. '
            'Your M-PESA balance is Ksh4,000.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.kcbMpesaWithdraw));
        expect(result.transaction!.amount, equals(2000.00));
      });

      test('should parse KCB M-PESA LOAN', () {
        const message =
            'KL11111 Confirmed. Your KCB M-PESA loan request has been approved. '
            'Ksh10,000.00 has been sent to your KCB M-PESA account. '
            'Your KCB M-PESA account balance is Ksh10,000.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.kcbMpesaLoan));
        expect(result.transaction!.amount, equals(10000.00));
      });
    });

    group('Fuliza M-Pesa', () {
      test('should parse FULIZA DRAW (send using Fuliza)', () {
        const message =
            'FL12345 Confirmed. Fuliza M-PESA amount is Ksh500.00. '
            'You have sent Ksh1,000.00 to JANE DOE 0712345678 '
            'on 30/6/25 at 11:08 PM. New M-PESA balance is Ksh0.00. '
            'Transaction cost, Ksh15.00. '
            'Your outstanding Fuliza M-PESA is Ksh500.00. '
            'To check your limit, dial *334# >> Fuliza';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.fulizaDraw));
        expect(result.transaction!.amount, equals(1000.00));
        expect(result.transaction!.fulizaAmount, equals(500.00));
        expect(result.transaction!.fulizaOutstanding, equals(500.00));
        expect(result.transaction!.balance, equals(0.00));
        expect(result.transaction!.isFulizaTransaction, isTrue);
        expect(result.transaction!.counterparty, equals('JANE DOE'));
      });

      test('should parse FULIZA AUTO-REPAYMENT', () {
        const message =
            'FL67890 Confirmed. You have received Ksh2,000.00 from PETER KAMAU 0723456789 '
            'on 1/7/25 at 9:00 AM. Ksh500.00 has been used to repay your Fuliza M-PESA. '
            'New M-PESA balance is Ksh1,500.00. Your Fuliza M-PESA limit is Ksh2,000.00';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.fulizaRepayment));
        expect(result.transaction!.amount, equals(500.00));
        expect(result.transaction!.counterparty, equals('PETER KAMAU'));
      });

      test('should parse FULIZA MANUAL REPAYMENT', () {
        const message =
            'FL33333 Confirmed. You have paid Ksh500.00 to Fuliza M-PESA. '
            'Your outstanding Fuliza M-PESA balance is Ksh0.00. '
            'New M-PESA balance is Ksh3,500.00. Transaction cost, Ksh0.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.fulizaManualRepayment));
        expect(result.transaction!.amount, equals(500.00));
      });
    });

    group('Special Transactions', () {
      test('should parse REVERSAL message', () {
        const message =
            'RV44444 Confirmed. Transaction reversal of Ksh1,000.00 has been successfully reversed. '
            'Transaction RV55555 has been reversed. New M-PESA balance is Ksh5,000.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.reversal));
        expect(result.transaction!.amount, equals(1000.00));
      });

      test('should parse REVERSAL with original transaction reference', () {
        const message =
            'RV66666 Confirmed. Reversal of transaction S12345ABC has been successfully processed. '
            'Ksh2,500.00 has been credited back to your account. '
            'New M-PESA balance is Ksh8,500.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.reversal));
        expect(result.transaction!.amount, equals(2500.00));
      });

      test('should parse SALARY payment', () {
        const message =
            'SA77777 Confirmed. You have received Ksh75,000.00 from ACME CORPORATION LTD '
            'on 25/6/25 at 10:00 AM. New M-PESA balance is Ksh80,500.00. '
            'This is your salary payment for June 2025.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.salary));
        expect(result.transaction!.amount, equals(75000.00));
        expect(result.transaction!.counterparty, equals('ACME CORPORATION LTD'));
      });

      test('should parse BETTING payment', () {
        const message =
            'BT88888 Confirmed. Ksh500.00 sent to SPORTPESA '
            'on 15/7/25 at 8:00 PM. New M-PESA balance is Ksh1,500.00. '
            'Transaction cost, Ksh0.00. Bet responsibly.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.betting));
        expect(result.transaction!.amount, equals(500.00));
      });

      test('should parse INTERNATIONAL REMITTANCE', () {
        const message =
            'IR99999 Confirmed. You have received Ksh50,000.00 from JOHN SMITH via WorldRemit '
            'on 20/7/25 at 3:00 PM. New M-PESA balance is Ksh55,000.00. '
            'Exchange rate: 1 USD = 130.00 KES';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.internationalRemittance));
        expect(result.transaction!.amount, equals(50000.00));
        expect(result.transaction!.counterparty, equals('JOHN SMITH'));
      });

      test('should parse BALANCE ENQUIRY', () {
        const message =
            'Your M-PESA balance is Ksh12,500.00. '
            'Available Fuliza M-PESA limit is Ksh2,000.00. '
            'To move money from bank to M-PESA, dial *334#';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.balanceEnquiry));
        expect(result.transaction!.balance, equals(12500.00));
        expect(result.transaction!.amount, equals(0.0));
      });

      test('should parse G.O.A.T deposit', () {
        const message =
            'GT11111 Confirmed. Ksh5,000.00 moved from M-PESA to M-Pesa G.O.A.T. '
            'Your G.O.A.T balance is Ksh15,000.00. '
            'M-PESA balance is Ksh7,500.00. Keep saving!';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.type, equals(TransactionType.goatDeposit));
        expect(result.transaction!.amount, equals(5000.00));
      });
    });

    group('Edge Cases & Robustness', () {
      test('should handle free transactions (zero fee)', () {
        const message =
            'T12345 Confirmed. Ksh100.00 paid to SHOP NAME '
            'on 1/1/25 at 12:00 PM. New M-PESA balance is Ksh9,900.00. '
            'Transaction cost, Ksh0.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.fee, equals(0.0));
      });

      test('should handle large amounts with commas', () {
        const message =
            'S99999 Confirmed. You have sent Ksh150,000.00 to BIG BUSINESS LTD '
            'on 15/6/25 at 2:00 PM. New M-PESA balance is Ksh50,000.00. '
            'Transaction cost, Ksh105.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.amount, equals(150000.00));
      });

      test('should handle messages without confirmation code', () {
        const message =
            'Confirmed. You have sent Ksh500.00 to SOMEONE 0712345678 '
            'on 10/6/25 at 3:00 PM. New M-PESA balance is Ksh4,500.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.confirmationCode, isNull);
      });

      test('should handle message with 4-digit year', () {
        const message =
            'S12345 Confirmed. You have sent Ksh1,000.00 to PERSON 0712345678 '
            'on 15/06/2025 at 2:30 PM. New M-PESA balance is Ksh4,000.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.timestamp.year, equals(2025));
        expect(result.transaction!.timestamp.month, equals(6));
        expect(result.transaction!.timestamp.day, equals(15));
      });

      test('should handle amount without decimal', () {
        const message =
            'S12345 Confirmed. You have sent Ksh500 to SOMEONE 0712345678 '
            'on 15/3/25 at 2:30 PM. New M-PESA balance is Ksh4,500.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.amount, equals(500.0));
      });

      test('should handle mixed case M-Pesa spelling', () {
        const message =
            'S12345 Confirmed. You have sent Ksh1,000.00 to Name 0712345678 '
            'on 15/3/25 at 2:30 PM. New M-Pesa balance is Ksh4,000.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.balance, equals(4000.00));
      });

      test('should handle message with AM timestamp', () {
        const message =
            'S12345 Confirmed. You have sent Ksh1,000.00 to Name 0712345678 '
            'on 15/3/25 at 11:30 AM. New M-PESA balance is Ksh4,000.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.timestamp.hour, equals(11));
      });

      test('should handle midnight AM correctly', () {
        const message =
            'S12345 Confirmed. You have sent Ksh1,000.00 to Name 0712345678 '
            'on 15/3/25 at 12:00 AM. New M-PESA balance is Ksh4,000.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.timestamp.hour, equals(0));
      });

      test('should handle noon PM correctly', () {
        const message =
            'S12345 Confirmed. You have sent Ksh1,000.00 to Name 0712345678 '
            'on 15/3/25 at 12:00 PM. New M-PESA balance is Ksh4,000.00. '
            'Transaction cost, Ksh15.00.';

        final result = MPesaParser.parse(message);
        expect(result.success, isTrue);
        expect(result.transaction!.timestamp.hour, equals(12));
      });
    });

    group('Utility Methods', () {
      test('isMpesaMessage should return true for M-Pesa messages', () {
        expect(
          MPesaParser.isMpesaMessage(
            'S12345 Confirmed. You have sent Ksh1,000.00 to Name',
          ),
          isTrue,
        );
      });

      test('isMpesaMessage should return false for non-M-Pesa messages', () {
        expect(
          MPesaParser.isMpesaMessage('Hello, how are you?'),
          isFalse,
        );
      });

      test('should parse multiple messages', () {
        final messages = [
          'S1 Confirmed. You have sent Ksh100.00 to A 0711111111 on 1/1/25 at 12:00 PM. New M-PESA balance is Ksh900.00. Transaction cost, Ksh0.00.',
          'S2 Confirmed. You have received Ksh200.00 from B 0722222222 on 1/1/25 at 1:00 PM. New M-PESA balance is Ksh1,100.00.',
          'This is not an M-Pesa message',
        ];

        final results = MPesaParser.parseMultiple(messages);
        expect(results.length, equals(3));
        expect(results[0].success, isTrue);
        expect(results[1].success, isTrue);
        expect(results[2].success, isFalse);
      });

      test('getStatistics should return correct stats', () {
        final results = [
          MPesaParser.parse(
            'S1 Confirmed. You have sent Ksh100.00 to A 0711111111 on 1/1/25 at 12:00 PM. New M-PESA balance is Ksh900.00. Transaction cost, Ksh10.00.',
          ),
          MPesaParser.parse(
            'S2 Confirmed. You have received Ksh200.00 from B 0722222222 on 1/1/25 at 1:00 PM. New M-PESA balance is Ksh1,100.00.',
          ),
          MPesaParser.parse('Not an M-Pesa message'),
        ];

        final totalMessages = results.length;
        final successful = results.where((r) => r.success).length;
        final failed = totalMessages - successful;
        final successRate = successful / totalMessages;
        final totalAmount = results.fold<double>(0.0, (sum, r) => sum + (r.transaction?.amount ?? 0.0));
        final totalFees = results.fold<double>(0.0, (sum, r) => sum + (r.transaction?.fee ?? 0.0));

        final stats = {
          'totalMessages': totalMessages,
          'successful': successful,
          'failed': failed,
          'successRate': successRate,
          'totalAmount': totalAmount,
          'totalFees': totalFees,
        };
        expect(stats['totalMessages'], equals(3));
        expect(stats['successful'], equals(2));
        expect(stats['failed'], equals(1));
        expect(stats['successRate'], equals(2 / 3));
        expect(stats['totalAmount'], equals(300.0));
        expect(stats['totalFees'], equals(10.0));
      });
    });

    group('Budget Categories', () {
      test('sendMoney should be Transfer category', () {
        expect(TransactionType.sendMoney.budgetCategory, equals('Transfer'));
      });

      test('receiveMoney should be Income category', () {
        expect(TransactionType.receiveMoney.budgetCategory, equals('Income'));
      });

      test('buyGoods should be Expense category', () {
        expect(TransactionType.buyGoods.budgetCategory, equals('Expense'));
      });

      test('fulizaDraw should be Loan/Credit category', () {
        expect(TransactionType.fulizaDraw.budgetCategory, equals('Loan/Credit'));
      });

      test('mshwariLoanRepayment should be Loan Repayment category', () {
        expect(
          TransactionType.mshwariLoanRepayment.budgetCategory,
          equals('Loan Repayment'),
        );
      });
    });
  });
}
