import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class LegalInfoScreen extends StatelessWidget {
  final String title;

  const LegalInfoScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: const Text(
            'ConnectCare — Reliable, Smart, Modern\n\n'
                '1. Platform Usage: ConnectCare connects users with verified professionals across medical, educational, and wellness categories.\n\n'
                '2. Token Economy & Billing: All consultations operate on pre-purchased wallet tokens billed transparently on a per-minute basis.\n\n'
                '3. Data & Consultation Privacy: All chat messages, audio/video sessions, and uploaded reports are encrypted and accessible only to you and your chosen specialist.\n\n'
                '4. Emergency Disclaimer: For life-threatening emergencies, please visit your nearest hospital emergency room immediately.',
            style: TextStyle(fontSize: 14, color: AppColors.textDark, height: 1.6),
          ),
        ),
      ),
    );
  }
}