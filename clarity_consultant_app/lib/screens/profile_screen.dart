import 'dart:convert';
import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// Consultant public profile: what clients see in the Clarity app.
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ProfileScreen({super.key, this.onOpenDrawer});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _categories = ['Technology', 'Healthcare', 'Legal', 'Finance', 'Career', 'Business'];

  UserModel? _user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    await ApiService().getProfileWithStats(); // refreshes currentUser
    if (!mounted) return;
    setState(() {
      _user = ApiService().currentUser;
      _isLoading = false;
    });
  }

  void _openEditor() {
    final user = _user ?? ApiService().currentUser;
    if (user == null) return;

    final nameCtrl = TextEditingController(text: user.name);
    final titleCtrl = TextEditingController(text: user.title ?? '');
    final rateCtrl = TextEditingController(text: user.hourlyRate > 0 ? user.hourlyRate.toStringAsFixed(0) : '');
    final bioCtrl = TextEditingController(text: user.bio ?? '');
    String category = _categories.contains(user.category) ? user.category! : _categories.first;
    String? avatar = user.avatar;
    bool saving = false;
    bool uploading = false;
    String? error;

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
              if (url == null) error = 'Could not upload the photo. Try again.';
            });
          }

          Future<void> save() async {
            final name = nameCtrl.text.trim();
            final rate = double.tryParse(rateCtrl.text.trim());
            if (name.isEmpty || rate == null || rate <= 0) {
              setSheet(() => error = 'Name and an hourly rate are required.');
              return;
            }
            setSheet(() {
              saving = true;
              error = null;
            });
            final res = await ApiService().updateProfile(
              name: name,
              title: titleCtrl.text.trim(),
              category: category,
              hourlyRate: rate,
              bio: bioCtrl.text.trim(),
              avatar: avatar,
            );
            if (!ctx.mounted) return;
            if (res['success'] == true) {
              Navigator.pop(ctx);
              _load();
              if (mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(const SnackBar(content: Text('Profile updated')));
              }
            } else {
              setSheet(() {
                saving = false;
                error = res['message'] ?? 'Could not update profile';
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 24),
            child: SingleChildScrollView(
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
                            style: IconButton.styleFrom(backgroundColor: AppConstants.primary),
                            icon: uploading
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.photo_camera_outlined, size: 18),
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
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: titleCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Professional title', hintText: 'e.g. Senior Tax Advisor'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(c))],
                    onChanged: (v) => setSheet(() => category = v ?? category),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: rateCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Hourly rate',
                      prefixText: '${AppConstants.currencySymbol} ',
                      suffixText: '/ hour',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: bioCtrl,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 600,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'About you',
                      hintText: 'Your experience and how you help clients',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (error != null) ...[
                    Text(error!, style: const TextStyle(color: AppConstants.callHangup, fontSize: 13)),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  ElevatedButton(
                    onPressed: saving || uploading ? null : save,
                    child: saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Save'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = _user ?? ApiService().currentUser;
    final bio = user?.bio?.trim() ?? '';

    return Scaffold(
      appBar: AppBar(
        leading: drawerButton(widget.onOpenDrawer),
        title: const Text('Profile'),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Edit profile', onPressed: _openEditor),
          const NotificationBell(),
        ],
      ),
      body: _isLoading && user == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.gutter),
                children: [
                  Column(
                    children: [
                      AppAvatar(name: user?.name ?? '?', url: user?.avatar, size: 96),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: Text(user?.name ?? '', style: textTheme.titleLarge, textAlign: TextAlign.center)),
                          const SizedBox(width: 4),
                          const Icon(Icons.verified_rounded, size: 18, color: AppConstants.primary),
                        ],
                      ),
                      if (user?.title?.isNotEmpty == true) ...[
                        const SizedBox(height: 2),
                        Text(user!.title!, style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary)),
                      ],
                      if (user?.category?.isNotEmpty == true) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Tag(user!.category!),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            _Stat(value: (user?.reviewsCount ?? 0) > 0 ? user!.rating.toStringAsFixed(1) : '—', label: 'Rating'),
                            const VerticalDivider(),
                            _Stat(value: '${user?.reviewsCount ?? 0}', label: 'Reviews'),
                            const VerticalDivider(),
                            _Stat(
                              value: '${AppConstants.currencySymbol}${user?.hourlyRate.toStringAsFixed(0) ?? '0'}',
                              label: 'Per hour',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  SectionHeader('About', trailing: TextButton(onPressed: _openEditor, child: const Text('Edit'))),
                  Text(
                    bio.isNotEmpty ? bio : 'Add a short bio so clients know how you can help.',
                    style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary, height: 1.6),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  const SectionHeader('Account'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.phone_iphone_rounded),
                          title: const Text('Sign-in number'),
                          subtitle: Text(user?.phone?.isNotEmpty == true ? user!.phone! : 'Not linked'),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: const Text('Edit profile'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _openEditor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Your sign-in number is managed by Ank Talks. Contact support to change it.',
                    style: textTheme.bodySmall,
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
