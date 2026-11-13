import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/repositories/wallet_repository.dart';

class RechargeTokensScreen extends StatefulWidget {
  const RechargeTokensScreen({super.key});

  @override
  State createState() => _RechargeTokensScreenState();
}

class _RechargeTokensScreenState extends State<RechargeTokensScreen> {
  int _selectedPackIndex = 1;
  String _selectedPaymentMethod = 'UPI (GPay / PhonePe / Paytm)';
  bool _isProcessing = false;

  final _packs = const [
    {'title': 'Basic Pack', 'tokens': 100, 'price': '₹99', 'bonus': ''},
    {'title': 'Popular Pack', 'tokens': 550, 'price': '₹499', 'bonus': '+50 Bonus'},
    {'title': 'Value Pack', 'tokens': 1250, 'price': '₹999', 'bonus': '+250 Bonus'},
    {'title': 'Pro Pack', 'tokens': 3000, 'price': '₹2,199', 'bonus': '+800 Bonus'},
  ];

  final _paymentMethods = const [
    'UPI (GPay / PhonePe / Paytm)',
    'Credit / Debit Card',
    'NetBanking',
  ];

  Future _processRecharge() async {
    setState(() => _isProcessing = true);
    final pack = _packs[_selectedPackIndex];
    final int tokens = pack['tokens'] as int;
    final String title = pack['title'] as String;

    await Future.delayed(const Duration(milliseconds: 800));
    final newBalance = await WalletRepository.addTokens(tokens, title);

    if (!mounted) return;
    setState(() => _isProcessing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('+$tokens Tokens added! New Balance: $newBalance Tokens'),
        backgroundColor: AppColors.successGreen,
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final selectedPack = _packs[_selectedPackIndex];

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Recharge Tokens'),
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
            const Text(
              'Select Token Package',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textDark),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _packs.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.22,
              ),
              itemBuilder: (context, index) {
                final pack = _packs[index];
                final isSelected = _selectedPackIndex == index;
                final bonus = pack['bonus'] as String;

                return InkWell(
                  onTap: () => setState(() => _selectedPackIndex = index),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.lightBlueBg : AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (bonus.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            margin: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: AppColors.successGreen.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              bonus,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.successGreen,
                              ),
                            ),
                          ),
                        Text(
                          '${pack['tokens']} Tokens',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pack['price'] as String,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            const Text(
              'Payment Method',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textDark),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: _paymentMethods.map((method) {
                  final isSelected = _selectedPaymentMethod == method;
                  return ListTile(
                    onTap: () => setState(() => _selectedPaymentMethod = method),
                    leading: Icon(
                      isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: isSelected ? AppColors.primaryBlue : AppColors.textGrey,
                    ),
                    title: Text(
                      method,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: ElevatedButton(
            onPressed: _isProcessing ? null : _processRecharge,
            child: _isProcessing
                ? const SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
            )
                : Text('Pay ${selectedPack['price']} & Add ${selectedPack['tokens']} Tokens'),
          ),
        ),
      ),
    );
  }
}