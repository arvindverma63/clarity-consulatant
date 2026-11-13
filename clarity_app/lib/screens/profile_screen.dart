import 'dart:convert';
import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:image_picker/image_picker.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'wallet_screen.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ProfileScreen({super.key, this.onOpenDrawer});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserModel? _user;
  int? _totalCalls;
  int? _totalMinutes;
  double? _balance;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    setState(() => _isLoading = true);
    // Real numbers only: wallet from the wallet API, calls from call history.
    final api = ApiService();
    final results = await Future.wait([
      api.getProfileWithStats(), // refreshes currentUser
      api.getWalletDetails(),
      api.getCallHistory(),
    ]);
    if (!mounted) return;
    final wallet = results[1] as Map<String, dynamic>?;
    final calls = results[2] as List;
    final completed = calls.where((c) => c.durationSeconds > 0).toList();
    setState(() {
      _user = api.currentUser;
      _balance = (wallet?['wallet_balance_inr'] as num?)?.toDouble();
      _totalCalls = completed.length;
      _totalMinutes = completed.fold<int>(0, (sum, c) => sum + (c.durationSeconds as int)) ~/ 60;
      _isLoading = false;
    });
  }

  void _showEditSheet() {
    final user = _user ?? ApiService().currentUser;
    if (user == null) return;

    final nameCtrl = TextEditingController(text: user.isGuest ? '' : user.name);
    String? avatar = user.avatar;
    bool saving = false;
    bool uploading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) {
          Future<void> pickPhoto() async {
            final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 800);
            if (picked == null) return;
            setSheet(() => uploading = true);
            final url = await ApiService().uploadAvatarBase64(base64Encode(await picked.readAsBytes()));
            setSheet(() {
              uploading = false;
              if (url != null) avatar = url;
            });
          }

          Future<void> save() async {
            final name = nameCtrl.text.trim();
            if (name.isEmpty) return;
            final messenger = ScaffoldMessenger.of(this.context);
            final nav = Navigator.of(ctx);
            setSheet(() => saving = true);
            final res = await ApiService().updateProfile(name: name, avatar: avatar);
            setSheet(() => saving = false);
            nav.pop();
            if (res['success'] == true) {
              _loadProfileData();
              messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
            } else {
              messenger.showSnackBar(SnackBar(
                content: Text(res['message'] ?? 'Could not update profile'),
                backgroundColor: AppConstants.callHangup,
              ));
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Edit profile', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xl),
                Center(
                  child: Stack(
                    children: [
                      AppAvatar(name: nameCtrl.text.isEmpty ? user.name : nameCtrl.text, url: avatar, size: 88),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: IconButton.filled(
                          onPressed: uploading ? null : pickPhoto,
                          icon: uploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.photo_camera_outlined, size: 18),
                          style: IconButton.styleFrom(backgroundColor: AppConstants.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: AppSpacing.xl),
                ElevatedButton(
                  onPressed: saving || uploading ? null : save,
                  child: saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ],
            ),
          );
        },
      ),
    );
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
    if (confirm != true) return;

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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = _user ?? ApiService().currentUser;
    final totalCalls = _totalCalls;
    final totalMinutes = _totalMinutes;
    final balance = _balance;

    return Scaffold(
      appBar: AppBar(
        leading: drawerButton(widget.onOpenDrawer),
        title: const Text('Profile'),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Edit profile', onPressed: _showEditSheet),
          const NotificationBell(),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadProfileData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.gutter),
                children: [
                  // Identity
                  Column(
                    children: [
                      AppAvatar(name: user?.name ?? '?', url: user?.avatar, size: 88),
                      const SizedBox(height: AppSpacing.md),
                      Text(user?.name ?? '', style: textTheme.titleLarge, textAlign: TextAlign.center),
                      if (user != null && user.contactLabel != user.name) ...[
                        const SizedBox(height: 2),
                        Text(user.contactLabel, style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary)),
                      ],
                      if (user?.isGuest == true) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'You are using a guest account. Sign in with your mobile number to keep your history across devices.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Stats
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            _Stat(value: totalCalls != null ? '$totalCalls' : '—', label: 'Consultations'),
                            const VerticalDivider(),
                            _Stat(value: totalMinutes != null ? '$totalMinutes' : '—', label: 'Minutes'),
                            const VerticalDivider(),
                            _Stat(
                              value: balance != null ? '${AppConstants.currencySymbol}${balance.toStringAsFixed(0)}' : '—',
                              label: 'Balance',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: const Text('Edit profile'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _showEditSheet,
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.account_balance_wallet_outlined),
                          title: const Text('Wallet'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const WalletScreen()),
                          ).then((_) => _loadProfileData()),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.logout_rounded, color: AppConstants.callHangup),
                          title: const Text('Sign out', style: TextStyle(color: AppConstants.callHangup)),
                          onTap: _handleLogout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(value, style: textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(label, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}
