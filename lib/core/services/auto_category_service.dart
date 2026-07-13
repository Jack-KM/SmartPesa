import 'dart:async';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/shared/services/local_storage_service.dart';

/// Provider for the AutoCategoryService singleton
final autoCategoryServiceProvider = Provider<AutoCategoryService>((ref) {
  final db = ref.watch(databaseProvider);
  final storage = ref.watch(localStorageServiceProvider);
  return AutoCategoryService(db, storage);
});

/// Stream provider for watching all category rules in real-time
final watchCategoryRulesProvider = StreamProvider<List<CategoryRule>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.categoryRules)
        ..orderBy([
          (r) => OrderingTerm.desc(r.priority),
          (r) => OrderingTerm.desc(r.createdAt),
        ]))
      .watch();
});

/// Future provider for fetching all category rules once
final categoryRulesProvider = FutureProvider<List<CategoryRule>>((ref) async {
  final db = ref.watch(databaseProvider);
  return db.getAllCategoryRules();
});

/// Result of predicting a category from transaction text
class PredictionResult {
  final String categoryName;
  final String? ruleKeyword;
  final bool isExactMatch;
  final double confidence;
  final String matchSource; // 'rule', 'category_name', or 'default'

  const PredictionResult({
    required this.categoryName,
    this.ruleKeyword,
    this.isExactMatch = false,
    required this.confidence,
    required this.matchSource,
  });

  @override
  String toString() =>
      'PredictionResult(category: $categoryName, keyword: $ruleKeyword, source: $matchSource, confidence: $confidence)';
}

/// Service that powers Cashew-inspired auto-categorization, rule matching, and self-learning.
class AutoCategoryService {
  final AppDatabase _db;
  final LocalStorageService _storage;

  AutoCategoryService(this._db, this._storage);

  /// Whether self-learning is enabled in user preferences (default true)
  bool get isAutoLearnEnabled {
    return _storage.getBool('auto_learn_categories') ?? true;
  }

  /// Toggle self-learning preference
  Future<void> setAutoLearnEnabled(bool enabled) async {
    await _storage.setBool('auto_learn_categories', enabled);
  }

  /// Predicts the best category for the given [text] (e.g. M-Pesa counterparty or notes).
  ///
  /// Steps (inspired by Cashew's `getSimilarAssociatedTitles`):
  /// 1. Check exact or substring keyword matches against the `CategoryRules` table.
  /// 2. If no rule matches, check if the text contains the name of an existing `Category`.
  /// 3. Returns null or a [PredictionResult].
  Future<PredictionResult?> predictCategory(
    String? text, {
    List<Category>? availableCategories,
  }) async {
    if (text == null || text.trim().isEmpty) return null;
    final cleanedText = text.trim();
    final lowerText = cleanedText.toLowerCase();

    // 1. Check CategoryRules table
    final matchedRule = await _db.findMatchingCategoryRule(cleanedText);
    if (matchedRule != null) {
      return PredictionResult(
        categoryName: matchedRule.categoryName,
        ruleKeyword: matchedRule.keyword,
        isExactMatch: matchedRule.isExactMatch,
        confidence: matchedRule.isExactMatch ? 1.0 : 0.9,
        matchSource: 'rule',
      );
    }

    // 2. Check if text contains any known category name (e.g., "Groceries", "Transport", "Rent")
    final categories = availableCategories ?? await _db.getAllCategories();
    for (final cat in categories) {
      final catNameLower = cat.name.toLowerCase();
      // Skip generic names during substring check
      if (catNameLower == 'other expenses' ||
          catNameLower == 'other income' ||
          catNameLower == 'general' ||
          catNameLower.length < 3) {
        continue;
      }
      if (lowerText.contains(catNameLower) || catNameLower.contains(lowerText)) {
        return PredictionResult(
          categoryName: cat.name,
          ruleKeyword: cat.name,
          isExactMatch: lowerText == catNameLower,
          confidence: 0.75,
          matchSource: 'category_name',
        );
      }
    }

    return null;
  }

  /// Self-learning algorithm: called whenever the user saves or confirms a transaction.
  /// If the user categorized a transaction with a distinct counterparty or merchant name,
  /// SmartPesa remembers this mapping so future transactions are categorized automatically!
  Future<bool> learnFromTransaction({
    required String? counterpartyOrTitle,
    required String categoryName,
    bool? autoLearnEnabled,
  }) async {
    final enabled = autoLearnEnabled ?? isAutoLearnEnabled;
    if (!enabled) return false;

    if (counterpartyOrTitle == null || counterpartyOrTitle.trim().isEmpty) {
      return false;
    }

    final cleaned = _cleanCounterpartyForLearning(counterpartyOrTitle);
    if (cleaned == null || cleaned.length < 3) return false;

    // Skip generic category names or numeric-only references
    if (categoryName == 'Other Expenses' ||
        categoryName == 'Other Income' ||
        categoryName == 'General' ||
        RegExp(r'^\d+$').hasMatch(cleaned)) {
      return false;
    }

    try {
      // Check if a rule already exists for this keyword
      final allRules = await _db.getAllCategoryRules();
      final existingRule = allRules
          .where((r) => r.keyword.trim().toLowerCase() == cleaned.toLowerCase())
          .firstOrNull;

      if (existingRule != null) {
        if (existingRule.categoryName != categoryName) {
          // Update existing rule with the user's latest category choice and boost priority
          await _db.updateCategoryRule(
            existingRule.copyWith(
              categoryName: categoryName,
              priority: existingRule.priority + 5,
              isAutoLearned: true,
            ),
          );
          return true;
        }
        return false; // Already mapped correctly
      }

      // Create new auto-learned rule
      await _db.insertCategoryRule(
        CategoryRulesCompanion.insert(
          keyword: cleaned.toUpperCase(),
          categoryName: categoryName,
          isExactMatch: const Value(false),
          priority: const Value(10),
          isAutoLearned: const Value(true),
        ),
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Clean counterparty string for rule creation (removes transaction codes, dates, and amounts)
  String? _cleanCounterpartyForLearning(String text) {
    var cleaned = text.trim();
    // Remove M-Pesa reference prefixes if included inside text like "[Ref:UG9QXAXODW]"
    cleaned = cleaned.replaceAll(RegExp(r'\[Ref:[^\]]+\]', caseSensitive: false), '');
    cleaned = cleaned.replaceAll(RegExp(r'\[Fuliza[^\]]+\]', caseSensitive: false), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s+•\s+.*$'), '');
    cleaned = cleaned.replaceAll(RegExp(r'[0-9]{8,12}'), ''); // phone numbers or account numbers
    cleaned = cleaned.replaceAll(RegExp(r'[.,;:()#@]+$'), '');
    cleaned = cleaned.trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  /// Batch apply auto-categorization rules to past transactions
  Future<int> autoCategorizePastTransactions() async {
    return _db.applyRulesToPastTransactions();
  }
}
