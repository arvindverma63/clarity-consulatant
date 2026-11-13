import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/professional_model.dart';

class ConsultationSummaryScreen extends StatefulWidget {
  final ProfessionalModel professional;
  final String mode;
  final int durationSeconds;
  final int tokensSpent;
  final int remainingBalance;

  const ConsultationSummaryScreen({
    super.key,
    required this.professional,
    required this.mode,
    required this.durationSeconds,
    required this.tokensSpent,
    required this.remainingBalance,
  });

  @override
  State createState() => _ConsultationSummaryScreenState();
}

class _ConsultationSummaryScreenState extends State<ConsultationSummaryScreen> {
  int _selectedRating = 5;
  final TextEditingController _reviewController = TextEditingController();

  String get _formattedDuration {
    final mins = (widget.durationSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (widget.durationSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Consultation Summary'),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              height: 76,
              width: 76,
              decoration: BoxDecoration(
                color: AppColors.successGreen.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.successGreen,
                size: 46,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Consultation Completed',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Session with ${widget.professional.name}',
              style: const TextStyle(fontSize: 14, color: AppColors.textGrey),
            ),
            const SizedBox(height: 22),

            // Billing Receipt Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: [
                  _billRow('Consultation Mode', widget.mode),
                  const Divider(height: 22, color: AppColors.borderLight),
                  _billRow('Total Duration', _formattedDuration),
                  const Divider(height: 22, color: AppColors.borderLight),
                  _billRow('Tokens Deducted', '- ${widget.tokensSpent} Tokens', isHighlight: true),
                  const Divider(height: 22, color: AppColors.borderLight),
                  _billRow('Remaining Wallet Balance', '${widget.remainingBalance} Tokens'),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Star Rating Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: [
                  const Text(
                    'Rate Your Experience',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final starIndex = index + 1;
                      return IconButton(
                        onPressed: () => setState(() => _selectedRating = starIndex),
                        icon: Icon(
                          starIndex <= _selectedRating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: AppColors.warningAmber,
                          size: 36,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _reviewController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Write feedback or notes about your consultation...',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Thank you! $_selectedRating★ review submitted.'),
                    backgroundColor: AppColors.successGreen,
                  ),
                );
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: const Text('Submit & Return Home'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _billRow(String label, String value, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: AppColors.textGrey)),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: isHighlight ? AppColors.errorRed : AppColors.textDark,
          ),
        ),
      ],
    );
  }
}