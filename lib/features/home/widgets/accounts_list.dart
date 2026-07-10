import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/core/utils/account_icons.dart';

/// Horizontal carousel of the user's accounts with live balances.
class AccountsList extends ConsumerWidget {
  const AccountsList({super.key});

  static const double _cardHeight = 152;
  static const double _cardWidth = 190;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsProvider);
    final transactionsAsync = ref.watch(transactionsProvider);

    return accountsAsync.when(
      data: (accounts) {
        if (accounts.isEmpty) {
          return const _EmptyAccountsState();
        }

        return transactionsAsync.when(
          data: (transactions) =>
              _AccountsCarousel(accounts: accounts, transactions: transactions),
          loading: () => const _AccountsLoadingState(),
          error: (_, __) => const _EmptyAccountsState(),
        );
      },
      loading: () => const _AccountsLoadingState(),
      error: (_, __) => const _EmptyAccountsState(),
    );
  }
}

/// Renders the animated horizontal list of [_AccountCard]s.
class _AccountsCarousel extends StatelessWidget {
  const _AccountsCarousel({required this.accounts, required this.transactions});

  final List<Account> accounts;
  final List<Transaction> transactions;

  double _calculateAccountBalance(
    Account account,
    List<Transaction> transactions,
  ) {
    double balance = account.initialBalance;

    for (final txn in transactions) {
      if (txn.accountId == account.id) {
        if (txn.type == 'income') {
          balance += txn.amount;
        } else {
          balance -= (txn.amount + txn.fee);
        }
      }
    }

    return balance;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AccountsList._cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        itemCount: accounts.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final account = accounts[index];
          final balance = _calculateAccountBalance(account, transactions);

          return _AnimatedEntrance(
            delay: index * 60,
            child: _AccountCard(account: account, balance: balance),
          );
        },
      ),
    );
  }
}

/// Simple fade + slide entrance animation used for staggered card reveal.
class _AnimatedEntrance extends StatelessWidget {
  const _AnimatedEntrance({required this.child, this.delay = 0});

  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 320 + delay),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0, end: 1),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(18 * (1 - value), 0),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// A single premium account balance card.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account, required this.balance});

  final Account account;
  final double balance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );

    final isMpesa = account.type.toLowerCase() == 'mpesa';
    const brandColor = Color(0xFF1D9E75);

    final backgroundColor = isMpesa
        ? brandColor
        : colorScheme.surfaceContainerHigh;
    final onBackgroundColor = isMpesa ? Colors.white : colorScheme.onSurface;
    final badgeColor = isMpesa
        ? Colors.white.withValues(alpha: 0.18)
        : colorScheme.primary.withValues(alpha: 0.12);
    final iconTint = isMpesa ? Colors.white : colorScheme.primary;

    return Container(
      width: AccountsList._cardWidth,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(24),
        border: isMpesa
            ? null
            : Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
        boxShadow: [
          BoxShadow(
            color: isMpesa
                ? brandColor.withValues(alpha: 0.32)
                : colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                child: buildAccountTypeIcon(
                  account.type,
                  size: 22,
                  tintColor: iconTint,
                  iconColor: iconTint,
                ),
              ),
              if (isMpesa)
                _AccountBadge(color: Colors.white.withValues(alpha: 0.16)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                account.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: onBackgroundColor.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                currencyFormat.format(balance),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: onBackgroundColor,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small pill badge used to label an account (e.g. "M-PESA").
class _AccountBadge extends StatelessWidget {
  const _AccountBadge({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'M-PESA',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Skeleton shimmer state shown while transactions/accounts are loading.
class _AccountsLoadingState extends StatelessWidget {
  const _AccountsLoadingState();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AccountsList._cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, __) => const _AccountCardSkeleton(),
      ),
    );
  }
}

class _AccountCardSkeleton extends StatefulWidget {
  const _AccountCardSkeleton();

  @override
  State<_AccountCardSkeleton> createState() => _AccountCardSkeletonState();
}

class _AccountCardSkeletonState extends State<_AccountCardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final base = colorScheme.surfaceContainerHighest;
    final highlight = colorScheme.surfaceContainerHigh.withValues(alpha: 0.6);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shift = _controller.value * 3 - 1;
        return Container(
          width: AccountsList._cardWidth,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment(shift - 1, 0),
              end: Alignment(shift + 1, 0),
              colors: [base, highlight, base],
            ),
          ),
        );
      },
    );
  }
}

/// Empty state prompting the user to add their first account.
class _EmptyAccountsState extends StatelessWidget {
  const _EmptyAccountsState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      height: AccountsList._cardHeight,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.account_balance_wallet_outlined,
                size: 28,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No accounts yet',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Add an account to get started',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
