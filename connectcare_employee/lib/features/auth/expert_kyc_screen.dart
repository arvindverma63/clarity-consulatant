import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../dashboard/expert_dashboard_screen.dart';

class ExpertKycScreen extends StatefulWidget {
  const ExpertKycScreen({super.key});

  @override
  State createState() => _ExpertKycScreenState();
}

class _ExpertKycScreenState extends State<ExpertKycScreen> {
  final _nameCtrl = TextEditingController();
  final _specialtyCtrl = TextEditingController();
  final _regNoCtrl = TextEditingController();
  final _expCtrl = TextEditingController();
  String _category = 'Medical';

  Future _submitKyc() async {
    if (_nameCtrl.text.trim().isEmpty || _regNoCtrl.text.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('exp_logged_in', true);
    await prefs.setString('exp_name', _nameCtrl.text.trim());
    await prefs.setString('exp_category', _category);
    await prefs.setString('exp_specialty', _specialtyCtrl.text.trim());
    await prefs.setString('exp_reg_no', _regNoCtrl.text.trim());
    await prefs.setString('exp_experience', _expCtrl.text.trim());
    await prefs.setBool('exp_kyc_done', true);

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ExpertDashboardScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Partner Registration & KYC')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select Category', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: ['Medical', 'Tutor', 'Wellness'].map((cat) {
                return ChoiceChip(
                  label: Text(cat),
                  selected: _category == cat,
                  selectedColor: AppColors.secondaryTeal,
                  labelStyle: TextStyle(
                    color: _category == cat ? Colors.white : AppColors.textDark,
                  ),
                  onSelected: (_) => setState(() => _category = cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(hintText: 'Full Name (e.g. Dr. Rahul Verma)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _specialtyCtrl,
              decoration: const InputDecoration(hintText: 'Qualification / Specialty (e.g. MBBS, MD)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _regNoCtrl,
              decoration: const InputDecoration(hintText: 'License / Council / ID Registration Number'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _expCtrl,
              decoration: const InputDecoration(hintText: 'Experience (e.g. 8 Yrs Exp)'),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondaryTeal),
              onPressed: _submitKyc,
              child: const Text('Submit KYC & Enter Dashboard'),
            ),
          ],
        ),
      ),
    );
  }
}