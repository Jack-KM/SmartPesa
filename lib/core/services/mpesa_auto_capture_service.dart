import 'dart:async';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/parser/m_pesa_parser.dart';
import 'package:smartpesa/core/services/auto_category_service.dart';
import 'package:smartpesa/core/services/notification_capture_channel.dart';
import 'package:smartpesa/core/services/notification_service.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/data/models/parsed_transaction.dart';
import 'package:smartpesa/data/models/transaction_type.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/shared/services/local_storage_service.dart';

/// Provider for the auto-capture service singleton.
final mpesaAutoCaptureServiceProvider = Provider<MpesaAutoCaptureService>(
  (ref) {
    final service = MpesaAutoCaptureService(
      db: ref.watch(databaseProvider),
      autoCategoryService: ref.watch(autoCategoryServiceProvider),
      notificationService: ref.watch(notificationServiceProvider),
      captureChannel: ref.watch(notificationCaptureChannelProvider),
      storage: ref.watch(localStorageServiceProvider),
    );
    ref.onDispose(() => service.dispose());
    return service;
  },
);

/// Preference key for the user's auto-capture toggle.
const kAutoCaptureEnabledKey = 'mpesa_auto_capture_enabled';

/// Service that orchestrates auto-capture of M-Pesa transactions
/// from Android notification listener data.
///
/// Reuses the existing:
/// - [MPesaParser] for message parsing
/// - [AutoCategoryService] for category prediction + self-learning
/// - [AppDatabase] for persistence (with duplicate detection)
/// - [NotificationService] for confirmation notifications
class MpesaAutoCaptureService {
  final AppDatabase db;
  final AutoCategoryService autoCategoryService;
  final NotificationService notificationService;
  final NotificationCaptureChannel captureChannel;
  final LocalStorageService storage;

  StreamSubscription? _subscription;
  bool _processing = false;
  final _queue = <Map<String, String>>[];

  MpesaAutoCaptureService({
    required this.db,
    required this.autoCategoryService,
    required this.notificationService,
    required this.captureChannel,
    required this.storage,
  });

  /// Whether the user has enabled auto-capture in Settings.
  bool get isEnabled => storage.getBool(kAutoCaptureEnabledKey) ?? false;

  /// Toggle auto-capture preference and start/stop the listener.
  Future<void> setEnabled(bool enabled) async {
    await storage.setBool(kAutoCaptureEnabledKey, enabled);
    if (enabled) {
      startListening();
    } else {
      stopListening();
    }
  }

  /// Start listening for M-Pesa notifications from the platform channel.
  /// Also drains any notifications that arrived while the app was killed.
  void startListening() {
    if (_subscription != null) return; // Already listening

    _subscription = captureChannel.notificationStream.listen(
      _onNotificationReceived,
      onError: (e) {
        // Stream error — log silently, don't crash the app
      },
    );

    // Process any notifications queued while app was dead
    _drainPendingNotifications();
  }

  /// Stop listening for notifications.
  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  void dispose() {
    stopListening();
  }

  /// Called for each incoming notification.
  /// Queues and processes serially to handle rapid notifications.
  void _onNotificationReceived(Map<String, String> data) {
    _queue.add(data);
    _processQueue();
  }

  /// Processes queued notifications one at a time.
  Future<void> _processQueue() async {
    if (_processing) return;
    _processing = true;

    try {
      while (_queue.isNotEmpty) {
        final data = _queue.removeAt(0);
        await _processNotification(data);
      }
    } finally {
      _processing = false;
    }
  }

  /// Drain notifications that arrived while the Flutter engine was down.
  Future<void> _drainPendingNotifications() async {
    try {
      final pending = await captureChannel.drainPendingNotifications();
      for (final data in pending) {
        _queue.add(data);
      }
      _processQueue();
    } catch (_) {
      // Silently ignore drain errors
    }
  }

  /// Core processing pipeline for a single notification.
  Future<void> _processNotification(Map<String, String> data) async {
    final text = data['text'];
    if (text == null || text.isEmpty) return;

    // 1. Parse with existing MPesaParser
    final parseResult = MPesaParser.parse(text);
    if (!parseResult.success) return; // Not a valid M-Pesa transaction message

    final parsed = parseResult.transaction!;

    // 2. Skip non-transactional types (balance enquiry, unknown)
    if (!parsed.type.affectsBalance) return;

    // 3. Duplicate detection: check if confirmationCode already exists in DB
    if (parsed.confirmationCode != null) {
      final isDuplicate = await _isDuplicate(parsed.confirmationCode!);
      if (isDuplicate) return; // Already saved — skip silently
    }

    // 4. Handle Fuliza transactions specially
    if (_isFulizaType(parsed.type)) {
      await _handleFulizaAutoCapture(parsed);
      return;
    }

    // 5. Auto-categorize using existing AutoCategoryService
    String categoryName;
    String transactionType; // 'income' or 'expense'

    final budgetCategory = parsed.type.budgetCategory;
    transactionType = budgetCategory == 'Income' ? 'income' : 'expense';

    // Try auto-prediction from counterparty/header
    final headerText = parsed.counterparty ??
        (parsed.type == TransactionType.airtimePurchase
            ? 'Airtime'
            : parsed.type.label);

    final prediction = await autoCategoryService.predictCategory(headerText);
    if (prediction != null) {
      categoryName = prediction.categoryName;
    } else {
      // Fallback based on transaction type
      categoryName = _defaultCategoryForType(parsed.type);
    }

    // 6. Resolve M-Pesa account ID
    final mpesaAccount = await db.getMPesaAccount();
    if (mpesaAccount == null) return; // No M-Pesa account configured
    final accountId = mpesaAccount.id;

    // 7. Build note with [Ref:...] tag for duplicate detection + [AutoCapture] marker
    final noteParts = <String>[];
    if (parsed.confirmationCode != null) {
      noteParts.add('[Ref:${parsed.confirmationCode}]');
    }
    noteParts.add('[AutoCapture]');
    if (parsed.notes != null) noteParts.add(parsed.notes!);
    final note = noteParts.join(' • ');

    // 8. Insert into Drift DB
    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: parsed.amount,
        fee: parsed.fee,
        category: categoryName,
        type: transactionType,
        timestamp: parsed.timestamp,
        accountId: accountId,
        header: Value(headerText),
        note: Value(note),
        balance: Value(parsed.balance),
        isLoanRelated: Value(parsed.type.isLoanRelated),
      ),
    );

    // 9. Self-learning: teach AutoCategoryService about this mapping
    try {
      await autoCategoryService.learnFromTransaction(
        counterpartyOrTitle: headerText,
        categoryName: categoryName,
      );
    } catch (_) {}

    // 10. Show local confirmation notification
    await notificationService.showTransactionSaved(
      type: parsed.type.label,
      amount: parsed.amount,
      counterparty: headerText,
    );
  }

  /// Check if a transaction with this confirmation code already exists.
  Future<bool> _isDuplicate(String refCode) async {
    try {
      return await db.transactionExistsWithRef(refCode);
    } catch (_) {
      return false;
    }
  }

  bool _isFulizaType(TransactionType type) {
    return type == TransactionType.fulizaDraw ||
        type == TransactionType.fulizaRepayment ||
        type == TransactionType.fulizaManualRepayment;
  }

  /// Handle Fuliza auto-capture (mirrors add_transaction_screen logic).
  Future<void> _handleFulizaAutoCapture(ParsedTransaction parsed) async {
    if (parsed.type == TransactionType.fulizaRepayment ||
        parsed.type == TransactionType.fulizaManualRepayment) {
      // Record as FulizaRepayment (same as manual flow)
      if (parsed.confirmationCode == null) return;

      final existingRepayments = await db.getAllFulizaRepayments();
      if (existingRepayments.any(
        (r) => r.confirmationCode == parsed.confirmationCode,
      )) {
        return; // Already recorded
      }

      await db.insertFulizaRepayment(
        FulizaRepaymentsCompanion.insert(
          confirmationCode: parsed.confirmationCode!,
          amount: parsed.amount,
          outstandingAfter: parsed.fulizaOutstanding ?? 0.0,
          availableLimit: Value(parsed.fulizaLimit),
          timestamp: parsed.timestamp,
          rawMessage: parsed.rawMessage,
        ),
      );

      await notificationService.showTransactionSaved(
        type: 'Fuliza Repayment',
        amount: parsed.amount,
        counterparty: 'Fuliza M-Pesa',
      );
    } else {
      // Fuliza Draw — try to merge with existing transaction matching ref
      if (parsed.confirmationCode == null) return;
      final refCode = parsed.confirmationCode!;

      // Check if a transaction with this ref already exists
      final exists = await db.transactionExistsWithRef(refCode);
      if (!exists) return; // No matching transaction yet — silently skip

      final allTransactions = await db.getAllTransactions();
      final existing = allTransactions.firstWhere(
        (tx) => (tx.note ?? '').contains('[Ref:$refCode]'),
      );

      // Don't double-apply Fuliza fee
      if ((existing.note ?? '').contains('[FulizaFee:')) return;

      final newFee = existing.fee + parsed.fee;
      final fulizaTags = <String>[
        '[FulizaFee:${parsed.fee.toStringAsFixed(2)}]',
        '[FulizaAmount:${parsed.amount.toStringAsFixed(2)}]',
      ];
      if (parsed.fulizaOutstanding != null) {
        fulizaTags.add(
          '[FulizaOutstanding:${parsed.fulizaOutstanding!.toStringAsFixed(2)}]',
        );
      }
      final updatedNote = (existing.note ?? '').isEmpty
          ? fulizaTags.join(' • ')
          : '${existing.note} • ${fulizaTags.join(' • ')}';

      await db.updateTransaction(
        existing.copyWith(
          fee: newFee,
          note: Value<String?>(updatedNote),
        ),
      );
    }
  }

  /// Default category based on transaction type when AutoCategoryService
  /// has no prediction.
  String _defaultCategoryForType(TransactionType type) {
    switch (type) {
      case TransactionType.receiveMoney:
      case TransactionType.salary:
      case TransactionType.internationalRemittance:
      case TransactionType.bankToMpesa:
        return 'Other Income';
      case TransactionType.airtimePurchase:
        return 'Internet & Airtime';
      case TransactionType.agentWithdrawal:
      case TransactionType.atmWithdrawal:
        return 'Other Expenses';
      case TransactionType.agentDeposit:
        return 'Other Income';
      default:
        return 'Other Expenses';
    }
  }
}
