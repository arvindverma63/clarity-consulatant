import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class WalletRepository {
  static Future getBalance() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('token_balance') ?? 1250;
  }

  static Future fetchTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('wallet_transactions') ?? [];
    if (saved.isNotEmpty) {
      return saved.map((e) => Map.from(jsonDecode(e))).toList();
    }

    return [
      {
        'id': 'tx_1',
        'title': 'Wallet Recharge (Starter Pack)',
        'type': 'credit',
        'tokens': 1250,
        'date': '2026-11-12 14:20',
      },
    ];
  }

  static Future deductSessionTokens({
    required String professionalId,
    required String professionalName,
    required String mode,
    required int tokensDeducted,
  }) async {
    final int platformCommission = (tokensDeducted * 0.35).round();
    final int expertEarning = tokensDeducted - platformCommission;

    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt('token_balance') ?? 1250;
    final updated = (current - tokensDeducted).clamp(0, 999999);
    await prefs.setInt('token_balance', updated);

    if (tokensDeducted != 0) {
      final List txList = List.from(await fetchTransactions());
      txList.insert(0, {
        'id': 'tx_${DateTime.now().millisecondsSinceEpoch}',
        'title': '$mode Consult • $professionalName',
        'type': 'debit',
        'tokens': tokensDeducted,
        'platform_commission': platformCommission,
        'expert_earning': expertEarning,
        'date': DateTime.now().toString().substring(0, 16),
      });
      await prefs.setStringList(
        'wallet_transactions',
        txList.map((e) => jsonEncode(e)).toList(),
      );
    }

    return updated;
  }

  static Future addTokens(int amount, String packageTitle) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt('token_balance') ?? 1250;
    final updated = current + amount;
    await prefs.setInt('token_balance', updated);

    final List txList = List.from(await fetchTransactions());
    txList.insert(0, {
      'id': 'tx_${DateTime.now().millisecondsSinceEpoch}',
      'title': 'Wallet Recharge ($packageTitle)',
      'type': 'credit',
      'tokens': amount,
      'date': DateTime.now().toString().substring(0, 16),
    });
    await prefs.setStringList(
      'wallet_transactions',
      txList.map((e) => jsonEncode(e)).toList(),
    );
    return updated;
  }
}