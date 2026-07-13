/// M-Pesa transaction types
enum TransactionType {
  // Core transfers
  sendMoney('Send Money', 'Expense'),
  receiveMoney('Receive Money', 'Income'),

  // Merchant payments
  buyGoods('Buy Goods', 'Expense'),
  payBill('Pay Bill', 'Expense'),
  pochiLaBiashara('Pochi la Biashara', 'Expense'),
  lipaNaMpesaOnline('Lipa na M-Pesa Online', 'Expense'),

  // Cash operations
  agentWithdrawal('Agent Withdrawal', 'Expense'),
  agentDeposit('Agent Deposit', 'Income'),
  atmWithdrawal('ATM Withdrawal', 'Expense'),

  // Airtime
  airtimePurchase('Airtime Purchase', 'Expense'),

  // Financial products
  mshwariDeposit('M-Shwari Deposit', 'Expense'),
  mshwariWithdraw('M-Shwari Withdraw', 'Income'),
  mshwariLoan('M-Shwari Loan', 'Income'),
  mshwariLoanRepayment('M-Shwari Loan Repayment', 'Expense'),
  mshwariLockDeposit('M-Shwari Lock Deposit', 'Expense'),
  mshwariLockWithdraw('M-Shwari Lock Withdraw', 'Income'),

  kcbMpesaDeposit('KCB M-Pesa Deposit', 'Expense'),
  kcbMpesaWithdraw('KCB M-Pesa Withdraw', 'Income'),
  kcbMpesaLoan('KCB M-Pesa Loan', 'Income'),
  kcbMpesaLoanRepayment('KCB M-Pesa Loan Repayment', 'Expense'),

  fulizaDraw('Fuliza Draw', 'Expense'),
  fulizaRepayment('Fuliza Repayment', 'Expense'),
  fulizaManualRepayment('Fuliza Manual Repayment', 'Expense'),

  goatDeposit('G.O.A.T Deposit', 'Expense'),
  goatWithdraw('G.O.A.T Withdraw', 'Income'),

  // Bank transfers
  bankTransfer('Bank Transfer', 'Expense'),
  bankToMpesa('Bank to M-Pesa', 'Income'),

  // Other
  salary('Salary', 'Income'),
  betting('Betting', 'Expense'),
  internationalRemittance('International Remittance', 'Income'),
  reversal('Reversal', 'Income'),
  requestMoney('Request Money', 'Income'),
  requestMoneyFulfillment('Request Money Fulfillment', 'Expense'),

  balanceEnquiry('Balance Enquiry', 'Expense'),
  unknown('Unknown', 'Expense');

  final String label;
  final String budgetCategory;

  const TransactionType(this.label, this.budgetCategory);
}
