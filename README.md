# SmartPesa

SmartPesa is a Flutter mobile app for tracking and managing your mobile money
finances — starting with M-Pesa. It parses SMS transaction messages, stores them
locally, and gives you insights into spending, budgets, loans, and transaction costs.

## Features

- **SMS Transaction Parsing** — Automatically extracts transactions (send, receive,
  paybill, buy goods, airtime, Fuliza, M-Shwari, KCB M-Pesa, reversals, agent,
  salary, betting, balance enquiries) from M-Pesa SMS text via a comprehensive parser.
- **Transactions** — Browse, filter, and add transactions manually. Filter by type,
  category, and date range with a month picker and transaction filters sheet.
- **Dashboard / Home** — At-a-glance balance card, account list, recent transactions,
  and quick access to your money overview.
- **Budgets** — Create, edit, and delete category budgets with progress tracking,
  an overview card, and spending insights/suggestions.
- **Loans** — Track loans and repayments, view loan details, and record repayments
  via a repayment sheet.
- **Fuliza** — Monitor Fuliza usage, limits, and outstanding amounts.
- **Transaction Costs** — Analyze the fees you pay across transactions and see cost
  breakdowns over time.
- **Settings** — Manage your profile, accounts, categories, appearance (theme mode and
  accent color), and data import/export. Preferences are persisted via
  `shared_preferences`.
- **Onboarding / Splash** — First-run splash and onboarding flow.
- **Local Notifications** — Shows a notification whenever a transaction is saved.

## Tech Stack

- **Flutter** with **Riverpod 3** for state management
- **Drift** (SQLite) for local persistence
- **go_router** for navigation
- **flutter_local_notifications** for notifications
- **fl_chart** for charts

## Getting Started

```bash
flutter pub get
flutter run
```

Run the tests with:

```bash
flutter test
```
