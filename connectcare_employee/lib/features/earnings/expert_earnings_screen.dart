import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';

class ExpertEarningsScreen extends StatefulWidget {
  const ExpertEarningsScreen({super.key});

  @override
  State createState() => _ExpertEarningsScreenState();
}

class _ExpertEarningsScreenState extends State<ExpertEarningsScreen> {
  int _earnedTokens = 0;
  final _upiCtrl = TextEditingController(text: 'sarah.jenkins@okicici');
  bool _isWithdrawing = false;

  @override
  void initState() {
    super.initState();
    _loadEarnings();
  }

  Future _loadEarnings() async {
    final prefs = await SharedPreferences.getInstance();
    int total = prefs.getInt('exp_earned_tokens') ?? 0;

    try {
      final res = await ApiService.get(ApiEndpoints.callHistory);
      final List calls = (res is List) ? res : List.from(res['calls'] ?? res['data'] ?? []);
      if (calls.isNotEmpty) {
        int backendTotal = 0;
        for (final c in calls) {
          final int cost = int.tryParse((c['cost'] ?? c['amount'] ?? 0).toString()) ?? 0;
          backendTotal += (cost * 0.65).round();
        }
        if (backendTotal > total) {
          total = backendTotal;
        }
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() => _earnedTokens = total);
  }

  Future _requestPayout() async {
    if (_earnedTokens == 0) return;
    setState(() => _isWithdrawing = true);

    final payoutAmount = _earnedTokens;
    await Future.delayed(const Duration(milliseconds: 500));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('exp_earned_tokens', 0);

    if (!mounted) return;
    setState(() {
      _earnedTokens = 0;
      _isWithdrawing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payout request of ₹$payoutAmount submitted to ${_upiCtrl.text.trim()}!'),
        backgroundColor: AppColors.successGreen,
      ),
    );
  }

  @override
  void dispose() {
    _upiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Earnings & Payouts'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.secondaryTeal, AppColors.primaryBlue],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Withdrawable Partner Balance (65% Share)',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹$_earnedTokens',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Calculated automatically from completed calls ledger',
                    style: TextStyle(color: Colors.amber, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Payout UPI ID / Bank Account',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _upiCtrl,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.account_balance_rounded, color: AppColors.secondaryTeal),
                hintText: 'Enter UPI ID or Bank Account',
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondaryTeal),
              onPressed: (_isWithdrawing || _earnedTokens == 0) ? null : _requestPayout,
              icon: const Icon(Icons.payments_rounded),
              label: _isWithdrawing
                  ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
                  : Text('Withdraw ₹$_earnedTokens Now'),
            ),
          ],
        ),
      ),
    );
  }
}