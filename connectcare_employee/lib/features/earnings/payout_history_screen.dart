import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class PayoutHistoryScreen extends StatelessWidget {
  const PayoutHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = const [
      {'title': 'Bank Transfer • ICICI ****4912', 'amount': '₹3,250', 'date': '05 Nov 2026', 'status': 'Paid'},
      {'title': 'UPI Payout • dr.priya@okicici', 'amount': '₹1,950', 'date': '28 Oct 2026', 'status': 'Paid'},
      {'title': 'UPI Payout • dr.priya@okicici', 'amount': '₹2,600', 'date': '19 Oct 2026', 'status': 'Paid'},
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Payout History'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: history.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = history[index];
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.lightBlueBg,
                  child: Icon(Icons.account_balance_rounded, color: AppColors.secondaryTeal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item['title']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 3),
                      Text(item['date']!, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item['amount']!,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.successGreen,
                      ),
                    ),
                    Text(
                      item['status']!,
                      style: const TextStyle(fontSize: 11, color: AppColors.successGreen),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}