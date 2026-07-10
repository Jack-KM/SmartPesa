import 'package:flutter/material.dart';

/// Maps an account [type] to its dedicated logo/image asset, when one exists.
const Map<String, String> accountLogoAssets = {
  'mpesa': 'assets/mpesa_logo.png',
  'airtel': 'assets/airtel_money_logo.png',
  'cash': 'assets/cash_icon.png',
};

/// Whether the given account [type] has a dedicated logo asset.
bool hasAccountLogo(String type) =>
    accountLogoAssets.containsKey(type.toLowerCase());

/// Builds the icon/logo widget for an account of the given [type].
///
/// When a logo asset exists it is shown as an [Image]. On colored surfaces
/// (e.g. the green M-Pesa card) pass [tintColor] to recolor the logo so it
/// stays visible. When no asset exists a Material [Icon] fallback is used with
/// [iconColor].
Widget buildAccountTypeIcon(
  String type, {
  double size = 28,
  Color? tintColor,
  Color? iconColor,
}) {
  final asset = accountLogoAssets[type.toLowerCase()];
  if (asset != null) {
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: tintColor,
      colorBlendMode: tintColor != null ? BlendMode.srcIn : null,
    );
  }
  return Icon(_fallbackAccountIcon(type), size: size, color: iconColor);
}

IconData _fallbackAccountIcon(String type) {
  switch (type.toLowerCase()) {
    case 'mpesa':
      return Icons.phone_android;
    case 'airtel':
      return Icons.sim_card;
    case 'bank':
      return Icons.account_balance;
    case 'cash':
      return Icons.money;
    default:
      return Icons.account_balance_wallet;
  }
}
