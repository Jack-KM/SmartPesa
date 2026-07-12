# Fixing Fuliza Double-Entry Issue

## The Problem

When you use Fuliza, M-Pesa sends **two** SMS messages for a single payment:

**SMS 1 — Standard Transaction**
```
UG7QXAORJU Confirmed. Ksh12,020.00 sent to Equity Paybill Account for account
497456#Loresho_44 on 7/7/26 at 11:59 AM New M-PESA balance is Ksh0.00.
Transaction cost, Ksh57.00.
```

**SMS 2 — Fuliza Message**
```
UG7QXAORJU Confirmed. Fuliza M-PESA amount is Ksh 452.28. Access Fee charged
Ksh 4.53. Total Fuliza M-PESA outstanding amount is Ksh456.81 due on 06/08/26.
```

The previous behaviour (WRONG) recorded both SMS as separate transactions
(`Ksh 12,020` + `Ksh 452.28`), inflating totals and skewing expense reports.

## Correct Behaviour

| Step | SMS | Result |
|------|-----|--------|
| 1 | Standard transaction | Transaction `Ksh 12,020`, fee `Ksh 57`, note `[Ref:UG7QXAORJU]` |
| 2 | Fuliza draw | Existing transaction note gains `[FulizaAmount:452.28] • [FulizaOutstanding:456.81]`; a **separate** `Ksh 4.53` expense transaction is created under *Fuliza Access Fee* |
| 3 | Fuliza repayment | Stored in the dedicated `FulizaRepayments` table (NOT a transaction) |

This keeps transaction totals accurate (`12,020 + 4.53`) while still tracking
Fuliza draws and repayments separately on the Fuliza screen.

## Solution

### Step 1 — `FulizaRepayments` table (`lib/data/db/fuliza_repayments_table.dart`)
Tracks Fuliza **repayments** separately because they are debt repayments, not
expenses.

### Step 2 — Database schema (`lib/data/db/database.dart`)
- Registered the table in `@DriftDatabase(tables: [...])`.
- Bumped `schemaVersion` `5 → 6`.
- Added `if (from < 6) await m.createTable(fulizaRepayments);` migration.
- Added `insertFulizaRepayment`, `getAllFulizaRepayments`,
  `getFulizaRepaymentsForPeriod`, `getLatestFulizaRepayment`.

### Step 3 — Smart paste (`lib/features/transactions/screens/add_transaction_screen.dart`)
`_pasteFromClipboard` now branches on the parsed type:
- **Repayment** (`fulizaRepayment` / `fulizaManualRepayment`) → writes to
  `FulizaRepayments` and returns without opening the add-transaction form.
- **Draw** (`fulizaDraw`) → updates the existing transaction (matched by
  `[Ref:...]`) and creates a separate *Fuliza Access Fee* expense transaction.
- **Standard** → normal flow with duplicate detection.

The parser model gained a `fulizaLimit` field so the available limit is captured
for repayments.

### Step 4 — Fuliza provider (`lib/features/fuliza/providers/fuliza_provider.dart`)
- Added `fulizaRepaymentsProvider` and `allFulizaRepaymentsProvider` reading from
  the new table.
- `fulizaSummaryProvider` now folds table-based repayments into `totalRepaid` and
  derives `currentOutstanding` from the most recent Fuliza event (draw or
  repayment).
- `fuliza_screen.dart` gained a **Repayments** section listing recorded
  repayments.

### Step 5 — Run migration
```bash
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
```

## Expected Behaviour

**Scenario 1 — Using Fuliza for a payment**
- Paste SMS 1 → `Ksh 12,020` (Equity) + `Ksh 57` fee.
- Paste SMS 2 → updates note with Fuliza tags + `Ksh 4.53` access-fee expense.
- Totals: `12,020 + 4.53 = 12,024.53`. No `452.28` double entry.

**Scenario 2 — Repaying Fuliza**
- Paste repayment SMS → stored in `FulizaRepayments` (not a transaction).
- Fuliza screen shows the repayment and updates the outstanding balance.

## Benefits
- No double entry — Fuliza draw amounts don't inflate transaction totals.
- Accurate expenses — only access fees are recorded as expenses.
- Separate Fuliza tracking — draws and repayments tracked in a dedicated table.
- Smart paste — automatically detects and routes Fuliza messages.
