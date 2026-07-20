# Smart Pesa — Project Brief

## What this app does
Smart Pesa is an offline-first personal budget app for Kenyans, built in Flutter.
It helps users see where their money actually goes so they can plan and manage it better. The core differentiator: users paste a copied M-Pesa SMS when adding a transaction, and the app auto-parses it into a structured transaction (amount, fee,
recipient/sender, transaction type, balance) instead of manual entry.

## Tech stack
- State management: Riverpod
- Local DB: Drift ORM — schema in `lib/data/db/`
- Routing: go_router
- Charts: fl_chart
- Data input: **Two modes:**
  1. **Clipboard paste** (original) — user copies M-Pesa SMS, taps "Paste M-Pesa"
     FAB, reviews parsed fields, then confirms.
  2. **Notification auto-capture** (new) — Android `NotificationListenerService`
     intercepts M-Pesa notifications and auto-saves transactions via
     `MpesaAutoCaptureService`. User enables this in Settings → M-Pesa Auto-Capture.
     No `READ_SMS` / `RECEIVE_SMS` permissions needed — only Notification Access.

## Core data flow
1. User copies an M-Pesa SMS on their phone (outside the app).
2. On the Add Transaction screen, user taps the "Paste M-Pesa" FAB.
3. App reads clipboard content via `Services.Clipboard`.
4. Parser (`lib/core/parser/mpesa_parser.dart` — adapt existing parser, don't
   rewrite from scratch) extracts: amount, transaction cost/fee, counterparty,
   transaction type (send/receive/paybill/till/withdraw/deposit/airtime),
   balance, timestamp.
5. Parsed fields pre-fill the Add Transaction form for user confirmation/edit
   (never auto-save without user seeing the parsed result first).
6. On confirm, insert into Drift — **transaction cost/fee is a required field
   on every insert, never optional or silently dropped** (this was a real bug
   before — see "Known issues" below).
7. Local notification confirms the transaction was saved.

## Database schema notes
- Every transaction record needs: `amount`, `fee` (transaction cost — can be
  zero, never null), `category`, `type`, `timestamp`, `account_id`,
  `note`/description, `isLoanRelated` (bool), `loanId` (nullable FK).
- Loans and transaction costs are NOT separate ledgers — every loan
  disbursement, repayment, and interest event must also write a normal
  transaction row (see Loans section) so it reflects in the daily balance.
- Amount shown in the transaction list = `amount + fee` combined. Detail view
  splits them out separately (see Transactions page below).

## Known issues / hard-won fixes (don't regress these)
- `fee` and `balance` fields were previously silently excluded from Drift
  inserts — always write a test asserting all parsed fields hit the DB.
- Guard all `double.parse()` calls on parsed SMS text — malformed/unexpected
  message formats should fail gracefully into a manual-entry fallback, not crash.
- Quote-of-the-day (home screen) previously re-fetched on every rebuild — fetch
  once per day in `initState`/provider, not on every widget build.

## Design system
- Material 3, modern/futuristic aesthetic, well-polished — avoid generic
  default Material look; use custom color schemes, elevation, and shape.
- Light and dark mode, switchable in Settings; dark mode should be true black
  (AMOLED-optimized) — not just Material's default dark grey surface.
- Accent color: user-selectable in Settings.
- Color scheme mode (light/dark/system): **system by default.**
- Bottom nav bar: animated transitions between tabs, but subtle — not flashy
  or over-designed.
- Currency: KES by default.
- M-Pesa green accent for M-Pesa-specific UI elements: `#1D9E75`.
- Phone numbers formatted as `+254 ...`.

## Screens

### 1. Home
- Header: time-of-day-based greeting + user's name, plus a random finance tip
  below it.
- Total balance, with total income and total expense shown beneath.
- Horizontal scrollable card list of the user's accounts.
- Chart of top spending categories (food, transport, etc.) — pick the fl_chart
  type that best fits a category breakdown (e.g. donut/pie or horizontal bar).
- List of most recent transactions.
- Two FABs: primary (add transaction manually), secondary (paste M-Pesa
  message to auto-populate a new transaction).

### 2. Transactions
- Header: search field + filter option (filter by transaction type/category/account).
- Horizontal month picker/scroller to switch the viewed month.
- Transactions grouped by date, with day-of-week + date as the group header
  (e.g. "Monday, 31 March"), and that day's net amount on the far right of
  the group header.
- Each transaction row: leading = category icon, header = transaction title,
  subtitle = one-line truncated note/description, trailing = amount
  (color-coded green/red) with a small up/down arrow icon indicating
  income/expense.
- Same two FABs as Home.

### 3. Budget
Design this from scratch (user is not experienced with budgeting, so keep it
simple and guided, not a blank slate):
- Per-category monthly budget limits, auto-suggested from the user's last
  1–3 months of category spending where data exists.
- Visual progress bar per category (safe/warning/over-budget color states).
- Notify/flag when a category is close to or over its limit.
- Simple "create budget" flow: pick categories → suggested or custom amount
  → confirm. Avoid multi-step wizards or finance jargon.
- Same two FABs as Home/Transactions.

### 4. Settings
- Login/Accounts management page.
- Import/export data.
- Accent color picker.
- Color scheme picker (light/dark/system — system default).
- Currency section (KES default).
- About the app.

## Hamburger menu (secondary pages)

### Loans
- Track money borrowed and lent. Loan events still appear in the main
  Transactions list (see schema note above).
- Track repayment progress so the user always knows how much they owe / are owed.
- Track interest earned or charged — interest events also post to Transactions.
- **Every loan event needs an explicit date and time**, since it affects that
  day's balance — don't default to "now" silently without letting the date/time
  be set/edited.

### Transaction Costs
- A dedicated page listing all transaction costs/fees over a selectable period.
- Purpose: let the user see if switching payment methods (e.g. till vs paybill
  vs bank) would meaningfully reduce fees paid.


## Coding conventions
- Riverpod: `AsyncNotifierProvider` for anything backed by Drift; plain
  `Provider` for derived/computed values.
- Keep parser logic isolated and unit-testable — no UI code inside the parser.
- Write a widget test for the clipboard-paste flow and unit tests for the
  parser covering all M-Pesa message types (sent, received, paybill, till,
  withdrawal, deposit, airtime, failed/malformed).

## What NOT to do
- Do not request `READ_SMS` or `RECEIVE_SMS` — use NotificationListenerService
  for auto-capture and clipboard-paste for manual entry.
- Auto-captured transactions (via notification listener) are auto-saved. Manual
  clipboard-pasted transactions still require user confirmation before saving.
- Do not treat transaction cost/fee as optional anywhere in the data model.
- Do not let loan or interest events bypass the main transactions table.
- Do not default dark mode to a dark grey surface — must be true black (AMOLED).