import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/network/auth_dependencies.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../authentication/presentation/login_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../calls/presentation/call_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String userName;
  final String phoneNumber;
  final String email;

  const ProfileScreen({
    super.key,
    this.userName = 'ConnectCare User',
    this.phoneNumber = '',
    this.email = '',
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileRepository _repository =
      ProfileRepository(AuthDependencies.apiClient);
  AuthUser? _profile;
  bool _isLoading = true;
  bool _hasError = false;
  bool _isSavingName = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final profile = await _repository.getProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: _profile?.name ?? widget.userName);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Personal information'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Full name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;

    setState(() => _isSavingName = true);
    try {
      final updated = await _repository.updateName(name);
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _isSavingName = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name updated successfully.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingName = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update name: $error')),
      );
    }
  }

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to access your account.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await AuthDependencies.authRepository.logout();
      if (!context.mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to log out: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = _profile?.name ?? widget.userName;
    final displayEmail = _profile?.email ?? widget.email;
    final avatarUrl = _profile?.avatar;
    final hasAvatar = avatarUrl != null &&
        Uri.tryParse(avatarUrl)?.hasAbsolutePath == true;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('My Profile',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold,
                      color: Color(0xFF173D3A))),
              const SizedBox(height: 24),
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
                      backgroundImage: hasAvatar ? NetworkImage(avatarUrl!) : null,
                      child: hasAvatar
                          ? null
                          : const Icon(Icons.person, size: 55,
                              color: AppTheme.primaryColor),
                    ),
                    const SizedBox(height: 12),
                    Text(displayName, style: const TextStyle(
                        fontSize: 21, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    if (displayEmail.isNotEmpty)
                      Text(displayEmail, style: TextStyle(color: Colors.grey.shade600))
                    else if (widget.phoneNumber.isNotEmpty)
                      Text('+91 ${widget.phoneNumber}',
                          style: TextStyle(color: Colors.grey.shade600)),
                    const SizedBox(height: 5),
                    Text('Welcome to ConnectCare',
                        style: TextStyle(color: Colors.grey.shade600)),
                    if (_isLoading || _isSavingName) ...[
                      const SizedBox(height: 12),
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                    if (_hasError) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _loadProfile,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Profile refresh failed · Retry'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 30),
              const Text('Account Settings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _profileTile(context, Icons.person_outline, 'Personal Information',
                  'Manage your profile details'),
              _profileTile(context, Icons.lock_outline, 'Password & Security',
                  'Manage account security'),
              _profileTile(context, Icons.notifications_outlined, 'Notifications',
                  'Notification preferences'),
              _profileTile(context, Icons.privacy_tip_outlined, 'Privacy Settings',
                  'Manage your privacy preferences'),
              _profileTile(context, Icons.language_outlined, 'Language',
                  'Choose your preferred language'),
              const SizedBox(height: 24),
              const Text('More',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _profileTile(context, Icons.settings_outlined, 'Settings',
                  'Manage app preferences'),
              _profileTile(context, Icons.history, 'Call History',
                  'View your consultation calls'),
              _profileTile(context, Icons.info_outline, 'About ConnectCare',
                  'App information'),
              _profileTile(context, Icons.help_outline, 'Help & Support',
                  'Get assistance'),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Text('ConnectCare • Care. Connect. Grow.',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileTile(BuildContext context, IconData icon, String title,
      String subtitle) => Card(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          leading: Icon(icon, color: AppTheme.primaryColor, size: 27),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.arrow_forward_ios, size: 15),
          onTap: () {
            if (title == 'Settings') {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()));
            } else if (title == 'Call History') {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const CallHistoryScreen()));
            } else if (title == 'Personal Information') {
              _editName();
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$title feature coming soon!')),
              );
            }
          },
        ),
      );
}
