import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/expert_model.dart';
import '../../core/repositories/expert_repository.dart';
import '../auth/expert_login_screen.dart';
import '../earnings/payout_history_screen.dart';
import '../schedule/manage_slots_screen.dart';
import 'edit_partner_profile_screen.dart';

class PartnerProfileScreen extends StatefulWidget {
  const PartnerProfileScreen({super.key});

  @override
  State createState() => _PartnerProfileScreenState();
}

class _PartnerProfileScreenState extends State<PartnerProfileScreen> {
  ExpertModel? _expert;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future _load() async {
    final data = await ExpertRepository.fetchProfile();
    if (!mounted) return;
    setState(() {
      _expert = data;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _expert == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final exp = _expert!;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Partner Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.secondaryTeal,
                    child: Text(
                      exp.name.split(' ').last[0],
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                exp.name,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const Icon(Icons.verified_rounded, color: AppColors.successGreen, size: 20),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(exp.specialty, style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
                        const SizedBox(height: 3),
                        Text(
                          'Reg: ${exp.registrationNumber} • ${exp.experience}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondaryTeal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.edit_outlined, color: AppColors.secondaryTeal),
                    title: const Text('Edit Qualification & Profile', style: TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      final updated = await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => EditPartnerProfileScreen(expert: exp)),
                      );
                      if (updated == true) _load();
                    },
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                  ListTile(
                    leading: const Icon(Icons.edit_calendar_outlined, color: AppColors.secondaryTeal),
                    title: const Text('Manage Availability Slots', style: TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ManageSlotsScreen()),
                      );
                    },
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined, color: AppColors.secondaryTeal),
                    title: const Text('Payout & Withdrawal History', style: TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PayoutHistoryScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                side: const BorderSide(color: AppColors.errorRed),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('exp_logged_in', false);
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const ExpertLoginScreen()),
                      (route) => false,
                );
              },
              icon: const Icon(Icons.logout_rounded, color: AppColors.errorRed),
              label: const Text(
                'Logout from Partner App',
                style: TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}