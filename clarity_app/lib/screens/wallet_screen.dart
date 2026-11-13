import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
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

  final Razorpay _razorpay = Razorpay();
  String? _payingPackageId; // package whose checkout is in progress

  @override
  void initState() {
    super.initState();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
    _fetchWallet();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  void _toast(String text, {bool error = false, bool success = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? AppConstants.callHangup : (success ? AppConstants.success : null),
    ));
  }

  /// 1. Ask the server for a Razorpay order, 2. open Razorpay Checkout.
  Future<void> _buy(Map<String, dynamic> package) async {
    if (_payingPackageId != null) return;
    setState(() => _payingPackageId = package['id']);

    final res = await ApiService().createPaymentOrder(package['id']);
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() => _payingPackageId = null);
      _toast(res['message'] ?? 'Could not start payment', error: true);
      return;
    }

    final order = res['data'];
    final user = ApiService().currentUser;
    final contact = user?.contactLabel ?? '';
    try {
      _razorpay.open({
        'key': order['key_id'],
        'order_id': order['order_id'],
        'amount': order['amount'],
        'currency': order['currency'],
        'name': 'Ank Talks',
        'description': '${package['minutes']} minutes of call time',
        'prefill': {
          if (contact.startsWith('+')) 'contact': contact,
        },
        'theme': {'color': '#0F766E'},
      });
    } catch (e) {
      setState(() => _payingPackageId = null);
      _toast('Could not open payment screen', error: true);
    }
  }

  /// 3. Razorpay says paid -> server verifies the signature and credits minutes.
  Future<void> _onPaymentSuccess(PaymentSuccessResponse r) async {
    final res = await ApiService().verifyPayment(
      orderId: r.orderId ?? '',
      paymentId: r.paymentId ?? '',
      signature: r.signature ?? '',
    );
    if (!mounted) return;
    setState(() => _payingPackageId = null);
    if (res['success'] == true) {
      _toast(res['message'] ?? 'Payment successful', success: true);
      _fetchWallet();
    } else {
      _toast(res['message'] ?? 'Payment could not be verified. Contact support if money was deducted.', error: true);
    }
  }

  void _onPaymentError(PaymentFailureResponse r) {
    if (!mounted) return;
    setState(() => _payingPackageId = null);
    // Code 2 = user closed the checkout; no need for an error colour.
    final cancelled = r.code == Razorpay.PAYMENT_CANCELLED;
    _toast(cancelled ? 'Payment cancelled' : (r.message ?? 'Payment failed'), error: !cancelled);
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('Wallet'), actions: const [NotificationBell()]),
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
                            child: _PackageCard(
                              package: pkg,
                              busy: _payingPackageId == pkg['id'],
                              onBuy: _payingPackageId == null ? () => _buy(pkg) : null,
                            ),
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
  final VoidCallback? onBuy;
  final bool busy;
  const _PackageCard({required this.package, required this.onBuy, this.busy = false});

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
                  style: ElevatedButton.styleFrom(minimumSize: const Size(64, 36), padding: const EdgeInsets.symmetric(horizontal: 16)),
                  child: busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Buy'),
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

