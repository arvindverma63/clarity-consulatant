import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import 'help_support_screen.dart';
import 'legal_info_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _callAlerts = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Settings & Privacy'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Push Notifications', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Booking reminders & wallet alerts'),
                  value: _pushNotifications,
                  activeThumbColor: AppColors.primaryBlue,
                  onChanged: (v) => setState(() => _pushNotifications = v),
                ),
                const Divider(height: 1, color: AppColors.borderLight),
                SwitchListTile(
                  title: const Text('Incoming Consultation Alerts', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Instant ring alerts when expert joins'),
                  value: _callAlerts,
                  activeThumbColor: AppColors.primaryBlue,
                  onChanged: (v) => setState(() => _callAlerts = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded, color: AppColors.primaryBlue),
                  title: const Text('Help & Support', style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
                    );
                  },
                ),
                const Divider(height: 1, color: AppColors.borderLight),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.primaryBlue),
                  title: const Text('Privacy Policy', style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const LegalInfoScreen(title: 'Privacy Policy'),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, color: AppColors.borderLight),
                ListTile(
                  leading: const Icon(Icons.description_outlined, color: AppColors.primaryBlue),
                  title: const Text('Terms & Conditions', style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const LegalInfoScreen(title: 'Terms & Conditions'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}