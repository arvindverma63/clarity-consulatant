import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/presence_service.dart';
import '../theme/app_theme.dart';
import '../widgets/delete_account_dialog.dart';
import '../widgets/ui.dart';
import 'login_screen.dart';
import 'main_shell_screen.dart';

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
    _checkServer();
  }

  Future<void> _checkServer() async {
    setState(() => _serverOnline = null);
    final ok = await ApiService().getPayouts() != null;
    if (mounted) setState(() => _serverOnline = ok);
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will stop receiving client calls on this phone until you sign in again.'),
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
    if (ok != true) return;
    await PresenceService().setOnline(false);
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

  Future<void> _deleteAccount() async {
    if (!await showDeleteAccountDialog(context) || !mounted) return;
    PresenceService().isOnline.value = false;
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
          const SectionHeader('Availability'),
          Card(
            child: ValueListenableBuilder<bool>(
              valueListenable: PresenceService().isOnline,
              builder: (_, online, _) => SwitchListTile(
                value: online,
                onChanged: (v) => PresenceService().setOnline(v),
                secondary: const Icon(Icons.wifi_tethering_rounded),
                title: const Text('Available for calls'),
                subtitle: Text(online ? 'Clients can call you now' : 'Clients can\'t call you'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader('Account'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Earnings & payouts'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => MainShellScreen.selectTab(context, ShellTab.earnings),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: AppConstants.callHangup),
                  title: const Text('Sign out', style: TextStyle(color: AppConstants.callHangup)),
                  onTap: _signOut,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.person_remove_outlined, color: AppConstants.callHangup),
                  title: const Text('Delete account', style: TextStyle(color: AppConstants.callHangup)),
                  subtitle: const Text('Permanently delete your expert account and data'),
                  onTap: _deleteAccount,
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
              subtitle: Text(AppConstants.apiBaseUrl, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
              trailing: IconButton(icon: const Icon(Icons.refresh_rounded), tooltip: 'Check again', onPressed: _checkServer),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader('About'),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline_rounded),
              title: Text('Ank Talks Expert'),
              subtitle: Text('Version 1.0.0'),
            ),
          ),
        ],
      ),
    );
  }
}
