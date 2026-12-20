import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/delete_account_dialog.dart';
import '../widgets/ui.dart';
import 'wallet_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const SettingsScreen({super.key, this.onOpenDrawer});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? _serverOnline; // null = checking

  @override
  void initState() {
    super.initState();
    _checkServerStatus();
  }

  Future<void> _checkServerStatus() async {
    setState(() => _serverOnline = null);
    try {
      await ApiService().getConsultants();
      if (mounted) setState(() => _serverOnline = true);
    } catch (_) {
      if (mounted) setState(() => _serverOnline = false);
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to book consultations.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ApiService().logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, _, _) => const LoginScreen(),
          transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
        ),
        (route) => false,
      );
    }
  }

  Future<void> _handleDeleteAccount() async {
    if (!await showDeleteAccountDialog(context) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (context, _, _) => const LoginScreen(),
        transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
      ),
      (route) => false,
    );
    messenger.showSnackBar(const SnackBar(content: Text('Your account has been deleted.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (statusText, statusColor) = switch (_serverOnline) {
      null => ('Checking…', AppConstants.textSecondary),
      true => ('Connected', AppConstants.success),
      false => ('Unreachable', AppConstants.callHangup),
    };

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('Settings'), actions: const [NotificationBell()]),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          const SectionHeader('Account'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Wallet'),
                  subtitle: const Text('Add call minutes'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: AppConstants.callHangup),
                  title: const Text('Sign out', style: TextStyle(color: AppConstants.callHangup)),
                  onTap: _handleLogout,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.person_remove_outlined, color: AppConstants.callHangup),
                  title: const Text('Delete account', style: TextStyle(color: AppConstants.callHangup)),
                  subtitle: const Text('Permanently delete your account and data'),
                  onTap: _handleDeleteAccount,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader('Connection'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: Row(
                children: [
                  const Text('Server'),
                  const SizedBox(width: AppSpacing.sm),
                  Tag(statusText, color: statusColor),
                ],
              ),
              subtitle: Text(
                AppConstants.apiBaseUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Check again',
                onPressed: _checkServerStatus,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader('About'),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline_rounded),
              title: Text('Ank Talks'),
              subtitle: Text('Version 1.0.0'),
            ),
          ),
        ],
      ),
    );
  }
}
