/// Enum representing all possible M-Pesa transaction types.
///
/// This covers the full spectrum of Safaricom M-Pesa services as of 2025,
/// including standard transfers, financial products (M-Shwari, KCB M-Pesa, Fuliza),
/// merchant payments, and utility transactions.
enum TransactionType {
  // ─── Core M-Pesa Transfers ───
  /// Sending money to another M-Pesa user
  sendMoney,

  /// Receiving money from another M-Pesa user
  receiveMoney,

  /// Withdrawing cash from an M-Pesa agent
  agentWithdrawal,

  /// Depositing cash at an M-Pesa agent
  agentDeposit,

  /// Withdrawing cash from an ATM using M-Pesa
  atmWithdrawal,

  // ─── Merchant Payments ───
  /// Paying via Buy Goods (Till Number) - in-store merchant payment
  buyGoods,

  /// Paying a bill via Paybill
  payBill,

  /// Pochi la Biashara - merchant receiving payment
  pochiLaBiashara,

  /// Lipa na M-Pesa Online - e-commerce/online payment
  lipaNaMpesaOnline,

  // ─── Airtime & Utilities ───
  /// Purchasing airtime for self or others
  airtimePurchase,

  // ─── Bank Integration ───
  /// Transferring money from M-Pesa to a bank account
  bankTransfer,

  /// Receiving money from a bank account to M-Pesa
  bankToMpesa,

  // ─── M-Shwari ───
  /// Moving money from M-Pesa to M-Shwari savings
  mshwariDeposit,

  /// Moving money from M-Shwari savings to M-Pesa
  mshwariWithdraw,

  /// Receiving an M-Shwari loan
  mshwariLoan,

  /// Repaying an M-Shwari loan
  mshwariLoanRepayment,

  /// Lock Savings Account deposit
  mshwariLockDeposit,

  /// Lock Savings Account withdrawal
  mshwariLockWithdraw,

  // ─── KCB M-Pesa ───
  /// Moving money from M-Pesa to KCB M-Pesa account
  kcbMpesaDeposit,

  /// Moving money from KCB M-Pesa to M-Pesa
  kcbMpesaWithdraw,

  /// Receiving a KCB M-Pesa loan
  kcbMpesaLoan,

  /// Repaying a KCB M-Pesa loan
  kcbMpesaLoanRepayment,

  // ─── Fuliza M-Pesa ───
  /// Using Fuliza overdraft to complete a transaction
  fulizaDraw,

  /// Automatic Fuliza repayment when money is received
  fulizaRepayment,

  /// Manual Fuliza repayment
  fulizaManualRepayment,

  // ─── Special Transactions ───
  /// Transaction reversal (refund)
  reversal,

  /// Receiving salary/wages via M-Pesa
  salary,

  /// Betting and gaming payments
  betting,

  /// International remittance (receiving from abroad)
  internationalRemittance,

  /// Requesting money from someone
  requestMoney,

  /// Sending money in response to a request
  requestMoneyFulfillment,

  /// Checking M-Pesa balance
  balanceEnquiry,

  /// M-Pesa G.O.A.T (Goal Oriented Account Tracker)
  goatDeposit,

  /// M-Pesa G.O.A.T withdrawal
  goatWithdraw,

  // ─── Fallback ───
  /// Used when the transaction type cannot be determined
  /// but the message is still recognizably M-Pesa
  unknown,
}

/// Extension methods for TransactionType
extension TransactionTypeExtension on TransactionType {
  /// Human-readable label for the transaction type
  String get label {
    switch (this) {
      case TransactionType.sendMoney:
        return 'Send Money';
      case TransactionType.receiveMoney:
        return 'Receive Money';
      case TransactionType.agentWithdrawal:
        return 'Agent Withdrawal';
      case TransactionType.agentDeposit:
        return 'Agent Deposit';
      case TransactionType.atmWithdrawal:
        return 'ATM Withdrawal';
      case TransactionType.buyGoods:
        return 'Buy Goods';
      case TransactionType.payBill:
        return 'Pay Bill';
      case TransactionType.pochiLaBiashara:
        return 'Pochi la Biashara';
      case TransactionType.lipaNaMpesaOnline:
        return 'Lipa na M-Pesa Online';
      case TransactionType.airtimePurchase:
        return 'Airtime Purchase';
      case TransactionType.bankTransfer:
        return 'Bank Transfer';
      case TransactionType.bankToMpesa:
        return 'Bank to M-Pesa';
      case TransactionType.mshwariDeposit:
        return 'M-Shwari Deposit';
      case TransactionType.mshwariWithdraw:
        return 'M-Shwari Withdraw';
      case TransactionType.mshwariLoan:
        return 'M-Shwari Loan';
      case TransactionType.mshwariLoanRepayment:
        return 'M-Shwari Loan Repayment';
      case TransactionType.mshwariLockDeposit:
        return 'M-Shwari Lock Deposit';
      case TransactionType.mshwariLockWithdraw:
        return 'M-Shwari Lock Withdraw';
      case TransactionType.kcbMpesaDeposit:
        return 'KCB M-Pesa Deposit';
      case TransactionType.kcbMpesaWithdraw:
        return 'KCB M-Pesa Withdraw';
      case TransactionType.kcbMpesaLoan:
        return 'KCB M-Pesa Loan';
      case TransactionType.kcbMpesaLoanRepayment:
        return 'KCB M-Pesa Loan Repayment';
      case TransactionType.fulizaDraw:
        return 'Fuliza Draw';
      case TransactionType.fulizaRepayment:
        return 'Fuliza Auto-Repayment';
      case TransactionType.fulizaManualRepayment:
        return 'Fuliza Manual Repayment';
      case TransactionType.reversal:
        return 'Reversal';
      case TransactionType.salary:
        return 'Salary';
      case TransactionType.betting:
        return 'Betting/Gaming';
      case TransactionType.internationalRemittance:
        return 'International Remittance';
      case TransactionType.requestMoney:
        return 'Request Money';
      case TransactionType.requestMoneyFulfillment:
        return 'Request Money Fulfillment';
      case TransactionType.balanceEnquiry:
        return 'Balance Enquiry';
      case TransactionType.goatDeposit:
        return 'M-Pesa G.O.A.T Deposit';
      case TransactionType.goatWithdraw:
        return 'M-Pesa G.O.A.T Withdraw';
      case TransactionType.unknown:
        return 'Unknown';
    }
  }

  /// Category for budget grouping
  String get budgetCategory {
    switch (this) {
      // Income
      case TransactionType.receiveMoney:
      case TransactionType.agentDeposit:
      case TransactionType.bankToMpesa:
      case TransactionType.salary:
      case TransactionType.internationalRemittance:
      case TransactionType.reversal:
      case TransactionType.requestMoneyFulfillment:
      case TransactionType.mshwariWithdraw:
      case TransactionType.kcbMpesaWithdraw:
      case TransactionType.goatWithdraw:
        return 'Income';

      // Transfers (internal movements)
      case TransactionType.sendMoney:
      case TransactionType.bankTransfer:
      case TransactionType.mshwariDeposit:
      case TransactionType.kcbMpesaDeposit:
      case TransactionType.mshwariLockDeposit:
      case TransactionType.mshwariLockWithdraw:
      case TransactionType.goatDeposit:
        return 'Transfer';

      // Withdrawals
      case TransactionType.agentWithdrawal:
      case TransactionType.atmWithdrawal:
        return 'Withdrawal';

      // Expenses
      case TransactionType.buyGoods:
      case TransactionType.payBill:
      case TransactionType.pochiLaBiashara:
      case TransactionType.lipaNaMpesaOnline:
      case TransactionType.airtimePurchase:
      case TransactionType.betting:
      case TransactionType.requestMoney:
        return 'Expense';

      // Loans & Credit
      case TransactionType.mshwariLoan:
      case TransactionType.kcbMpesaLoan:
      case TransactionType.fulizaDraw:
        return 'Loan/Credit';

      // Loan Repayments
      case TransactionType.mshwariLoanRepayment:
      case TransactionType.kcbMpesaLoanRepayment:
      case TransactionType.fulizaRepayment:
      case TransactionType.fulizaManualRepayment:
        return 'Loan Repayment';

      // Informational (no money movement)
      case TransactionType.balanceEnquiry:
      case TransactionType.unknown:
        return 'Informational';
    }
  }

  /// Whether this transaction type affects the M-Pesa balance
  bool get affectsBalance {
    switch (this) {
      case TransactionType.balanceEnquiry:
      case TransactionType.unknown:
        return false;
      default:
        return true;
    }
  }

  /// Whether this is a loan-related transaction
  bool get isLoanRelated {
    switch (this) {
      case TransactionType.mshwariLoan:
      case TransactionType.mshwariLoanRepayment:
      case TransactionType.kcbMpesaLoan:
      case TransactionType.kcbMpesaLoanRepayment:
      case TransactionType.fulizaDraw:
      case TransactionType.fulizaRepayment:
      case TransactionType.fulizaManualRepayment:
        return true;
      default:
        return false;
    }
  }

  /// Whether this is a merchant payment
  bool get isMerchantPayment {
    switch (this) {
      case TransactionType.buyGoods:
      case TransactionType.payBill:
      case TransactionType.pochiLaBiashara:
      case TransactionType.lipaNaMpesaOnline:
        return true;
      default:
        return false;
    }
  }
}
