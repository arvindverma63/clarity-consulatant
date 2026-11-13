import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// Earnings (from completed calls) and payout requests saved on the server.
class ConsultantEarningsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ConsultantEarningsScreen({super.key, this.onOpenDrawer});

  @override
  State<ConsultantEarningsScreen> createState() => _ConsultantEarningsScreenState();
}

class _ConsultantEarningsScreenState extends State<ConsultantEarningsScreen> {
  bool _isLoading = true;
  bool _failed = false;
  Map<String, dynamic> _balance = {};
  List<dynamic> _requests = [];
  num _minAmount = 100;
  List<CallSessionModel> _paidCalls = [];

  final _money = NumberFormat('#,##0.00');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([ApiService().getPayouts(), ApiService().getCallHistory()]);
    if (!mounted) return;
    final payouts = results[0] as Map<String, dynamic>?;
    final calls = results[1] as List<CallSessionModel>;
    final myId = ApiService().currentUser?.id;
    setState(() {
      _isLoading = false;
      _failed = payouts == null;
      if (payouts != null) {
        _balance = Map<String, dynamic>.from(payouts['balance'] ?? {});
        _requests = payouts['requests'] ?? [];
        _minAmount = payouts['min_amount'] ?? 100;
      }
      _paidCalls = calls.where((c) => c.receiverId == myId && c.totalCost > 0).toList();
    });
  }

  String _rs(num? v) => '${AppConstants.currencySymbol}${_money.format(v ?? 0)}';

  void _openRequestSheet() {
    final available = (_balance['available'] as num?) ?? 0;
    if (available < _minAmount) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('You need at least ${_rs(_minAmount)} available to request a payout.'),
      ));
      return;
    }

    final amountCtrl = TextEditingController(text: available.toStringAsFixed(0));
    final detailsCtrl = TextEditingController();
    String method = 'upi';
    bool sending = false;
    String? error;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) {
          final textTheme = Theme.of(context).textTheme;
          Future<void> submit() async {
            final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
            setSheet(() {
              sending = true;
              error = null;
            });
            final res = await ApiService().requestPayout(
              amount: amount,
              method: method,
              accountDetails: detailsCtrl.text.trim(),
            );
            if (!ctx.mounted) return;
            if (res['success'] == true) {
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(
                  content: Text('Payout of ${_rs(amount)} requested. We\'ll notify you when it\'s paid.'),
                  backgroundColor: AppConstants.success,
                ));
              }
              _load();
            } else {
              setSheet(() {
                sending = false;
                error = res['message'] ?? 'Could not request payout';
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Request payout', style: textTheme.titleLarge),
                const SizedBox(height: 4),
                Text('Available: ${_rs(available)}', style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary)),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                  decoration: InputDecoration(labelText: 'Amount', prefixText: '${AppConstants.currencySymbol} '),
                ),
                const SizedBox(height: AppSpacing.md),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'upi', label: Text('UPI'), icon: Icon(Icons.qr_code_2_rounded)),
                    ButtonSegment(value: 'bank', label: Text('Bank transfer'), icon: Icon(Icons.account_balance_outlined)),
                  ],
                  selected: {method},
                  onSelectionChanged: (s) => setSheet(() => method = s.first),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: detailsCtrl,
                  minLines: method == 'bank' ? 2 : 1,
                  maxLines: method == 'bank' ? 3 : 1,
                  decoration: InputDecoration(
                    labelText: method == 'upi' ? 'UPI ID' : 'Account holder, account number, IFSC',
                    hintText: method == 'upi' ? 'name@okaxis' : 'A. Rivera, 1234567890, HDFC0001234',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(error!, style: textTheme.bodySmall?.copyWith(color: AppConstants.callHangup)),
                ],
                const SizedBox(height: AppSpacing.lg),
                ElevatedButton(
                  onPressed: sending ? null : submit,
                  child: sending
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Submit request'),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Ank Talks reviews requests and sends the money to the account above, usually within a few working days.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = ApiService().currentUser;

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('Earnings & payouts'), actions: const [NotificationBell()]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 80),
                      EmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: 'Could not load earnings',
                        message: 'Check your connection and try again.',
                        action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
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
                        decoration: BoxDecoration(color: AppConstants.primaryDark, borderRadius: AppRadius.lgAll),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Available to withdraw', style: textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _rs(_balance['available'] as num?),
                              style: textTheme.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const Divider(color: Colors.white24),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                _HeroStat(label: 'Total earned', value: _rs(_balance['earned'] as num?)),
                                _HeroStat(label: 'Pending', value: _rs(_balance['pending'] as num?)),
                                _HeroStat(label: 'Paid out', value: _rs(_balance['paid'] as num?)),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _openRequestSheet,
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppConstants.primaryDark,
                                ),
                                child: const Text('Request payout'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Your rate is ${AppConstants.currencySymbol}${user?.hourlyRate.toStringAsFixed(0) ?? '0'}/hour. '
                        'Earnings are added when a paid consultation ends.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      const SectionHeader('Payout requests'),
                      if (_requests.isEmpty)
                        Text('No payout requests yet.', style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary))
                      else
                        Card(
                          child: Column(
                            children: [
                              for (var i = 0; i < _requests.length; i++) ...[
                                if (i > 0) const Divider(),
                                _PayoutTile(request: Map<String, dynamic>.from(_requests[i]), format: _rs),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xl),

                      const SectionHeader('Earnings from consultations'),
                      if (_paidCalls.isEmpty)
                        Text(
                          'No paid consultations yet. Stay available in Studio to receive client calls.',
                          style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary),
                        )
                      else
                        Card(
                          child: Column(
                            children: [
                              for (var i = 0; i < _paidCalls.length; i++) ...[
                                if (i > 0) const Divider(),
                                ListTile(
                                  leading: AppAvatar(name: _paidCalls[i].peerName ?? '?', url: _paidCalls[i].peerAvatar, size: 40),
                                  title: Text(_paidCalls[i].peerName ?? 'Client'),
                                  subtitle: Text(
                                    '${(_paidCalls[i].durationSeconds / 60).ceil()} min'
                                    '${_paidCalls[i].startTime != null ? ' · ${_date(_paidCalls[i].startTime!)}' : ''}',
                                    style: textTheme.bodySmall,
                                  ),
                                  trailing: Text(
                                    '+${_rs(_paidCalls[i].totalCost)}',
                                    style: textTheme.titleSmall?.copyWith(color: AppConstants.success),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
      ),
    );
  }

  String _date(String raw) {
    final d = DateTime.tryParse(raw);
    return d == null ? '' : DateFormat('d MMM, h:mm a').format(d);
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  const _HeroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _PayoutTile extends StatelessWidget {
  final Map<String, dynamic> request;
  final String Function(num?) format;
  const _PayoutTile({required this.request, required this.format});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final status = '${request['status']}';
    final (label, color) = switch (status) {
      'paid' => ('Paid', AppConstants.success),
      'rejected' => ('Rejected', AppConstants.callHangup),
      _ => ('Pending', AppConstants.accent),
    };
    final created = DateTime.tryParse('${request['created_at']}')?.toLocal();
    final note = '${request['admin_note'] ?? ''}'.trim();
    return ListTile(
      title: Text(format(request['amount_inr'] as num?), style: textTheme.titleSmall),
      subtitle: Text(
        [
          '${'${request['method']}'.toUpperCase()} · ${request['account_details']}',
          if (created != null) DateFormat('d MMM y').format(created),
          if (note.isNotEmpty) note,
        ].join('\n'),
        style: textTheme.bodySmall,
      ),
      isThreeLine: true,
      trailing: Tag(label, color: color),
    );
  }
}
