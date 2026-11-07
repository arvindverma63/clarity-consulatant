import 'package:flutter/material.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class WalletScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const WalletScreen({super.key, this.onOpenDrawer});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  double _walletBalance = 0;
  int _availableMinutes = 0;
  List<dynamic> _packages = [];
  List<dynamic> _transactions = [];
  String _selectedPaymentMethod = 'UPI';

  static const _paymentMethods = [
    ('UPI', 'Google Pay, PhonePe, Paytm, BHIM', Icons.qr_code_2_rounded),
    ('Card', 'Debit or credit card', Icons.credit_card_rounded),
    ('NetBanking', 'All major Indian banks', Icons.account_balance_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _fetchWallet();
  }

  Future<void> _fetchWallet() async {
    setState(() => _isLoading = true);
    final data = await ApiService().getWalletDetails();
    if (!mounted) return;

    setState(() {
      _loadFailed = data == null;
      if (data != null) {
        _walletBalance = (data['wallet_balance_inr'] as num?)?.toDouble() ?? 0;
        _availableMinutes = (data['available_minutes'] as num?)?.toInt() ?? 0;
        _packages = data['packages'] ?? [];
        _transactions = data['transactions'] ?? [];
      }
      _isLoading = false;
    });
  }

  void _showCheckoutSheet(Map<String, dynamic> package) {
    final minutes = package['minutes'] as int;
    final price = package['price_inr'] as num;
    final title = package['title'] as String;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final textTheme = Theme.of(context).textTheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Checkout', style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppConstants.background,
                      borderRadius: AppRadius.mdAll,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: textTheme.titleSmall),
                              Text('$minutes minutes of call time', style: textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Text('${AppConstants.currencySymbol}$price', style: textTheme.titleLarge),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Payment method', style: textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  for (final (key, label, icon) in _paymentMethods)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _PaymentOption(
                        title: key,
                        subtitle: label,
                        icon: icon,
                        selected: _selectedPaymentMethod == key,
                        onTap: () => setSheetState(() => _selectedPaymentMethod = key),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final messenger = ScaffoldMessenger.of(this.context);
                      final res = await ApiService().topupWallet(
                        packageId: package['id'],
                        minutes: minutes,
                        amountInr: price.toDouble(),
                        paymentMethod: _selectedPaymentMethod,
                      );
                      if (res['success'] == true) {
                        _fetchWallet();
                        messenger.showSnackBar(SnackBar(
                          content: Text('$minutes minutes added to your wallet'),
                          backgroundColor: AppConstants.success,
                        ));
                      } else {
                        messenger.showSnackBar(SnackBar(
                          content: Text(res['message'] ?? 'Payment failed'),
                          backgroundColor: AppConstants.callHangup,
                        ));
                      }
                    },
                    child: Text('Pay ${AppConstants.currencySymbol}$price'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('Wallet')),
      body: RefreshIndicator(
        onRefresh: _fetchWallet,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadFailed
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 80),
                      EmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: 'Could not load your wallet',
                        message: 'Check your connection and try again.',
                        action: OutlinedButton(onPressed: _fetchWallet, child: const Text('Retry')),
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.gutter),
                    children: [
                      // Balance
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: AppConstants.primaryDark,
                          borderRadius: AppRadius.lgAll,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Available call time', style: textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                            const SizedBox(height: AppSpacing.xs),
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: '$_availableMinutes',
                                  style: textTheme.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                                TextSpan(
                                  text: ' min',
                                  style: textTheme.titleMedium?.copyWith(color: Colors.white70),
                                ),
                              ]),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const Divider(color: Colors.white24),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Wallet balance  ${AppConstants.currencySymbol}${_walletBalance.toStringAsFixed(2)}',
                              style: textTheme.bodyMedium?.copyWith(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      const SectionHeader('Add minutes'),
                      if (_packages.isEmpty)
                        Text('No packages available right now.', style: textTheme.bodyMedium)
                      else
                        for (final pkg in _packages)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md),
                            child: _PackageCard(package: pkg, onBuy: () => _showCheckoutSheet(pkg)),
                          ),

                      if (_transactions.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        const SectionHeader('Recent activity'),
                        Card(
                          child: Column(
                            children: [
                              for (var i = 0; i < _transactions.length; i++) ...[
                                if (i > 0) const Divider(),
                                _TransactionTile(tx: _transactions[i]),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  final Map<String, dynamic> package;
  final VoidCallback onBuy;
  const _PackageCard({required this.package, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isPopular = package['is_popular'] == true;
    final discount = package['discount'];

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: BorderSide(color: isPopular ? AppConstants.primary : AppConstants.border, width: isPopular ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text('${package['title']}', style: textTheme.titleMedium)),
                      if (isPopular) ...[const SizedBox(width: AppSpacing.sm), const Tag('Popular')],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('${package['minutes']} minutes', style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary)),
                  if (discount != null) Text('$discount', style: textTheme.bodySmall?.copyWith(color: AppConstants.success)),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${AppConstants.currencySymbol}${package['price_inr']}', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                ElevatedButton(
                  onPressed: onBuy,
                  style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 16)),
                  child: const Text('Buy'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final dynamic tx;
  const _TransactionTile({required this.tx});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isCredit = tx['type'] == 'credit';
    final color = isCredit ? AppConstants.success : AppConstants.callHangup;
    final date = '${tx['created_at'] ?? ''}';

    return ListTile(
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withValues(alpha: 0.1),
        child: Icon(isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, size: 18, color: color),
      ),
      title: Text('${tx['description'] ?? ''}', style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
      subtitle: date.isNotEmpty ? Text(date, style: textTheme.bodySmall) : null,
      trailing: Text(
        '${isCredit ? '+' : '−'}${tx['minutes_added'] ?? 0} min',
        style: textTheme.labelLarge?.copyWith(color: color),
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected ? AppConstants.primarySoft : AppConstants.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(color: selected ? AppConstants.primary : AppConstants.border),
      ),
      child: InkWell(
        borderRadius: AppRadius.mdAll,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: selected ? AppConstants.primary : AppConstants.textSecondary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleSmall),
                    Text(subtitle, style: textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? AppConstants.primary : AppConstants.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
