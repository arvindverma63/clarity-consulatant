import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../constants.dart';
import '../services/api_service.dart';
import '../services/call_notification_service.dart';
import '../services/presence_service.dart';
import '../theme/app_theme.dart';
import '../widgets/clarity_logo.dart';
import '../widgets/google_sign_in_button.dart';
import 'main_shell_screen.dart';
import 'consultant_registration_screen.dart';

/// Consultant sign-in: Google (and mobile number + SMS code when enabled). Only a Gmail or
/// number that Ank Talks has linked to a consultant account can sign in.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpSent = false;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String get _phone => _phoneController.text.trim();

  /// Phone sign-in is behind a link until SMS delivery is approved; reviewer numbers need no SMS.
  bool _usePhone = false;
  bool get _phoneMode => AppConstants.phoneLoginEnabled || _usePhone;

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: isError ? AppConstants.callHangup : null));
  }

  Future<void> _sendOtp() async {
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(_phone)) {
      _showMessage('Enter a valid 10-digit mobile number.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    final result = await ApiService().sendOtp(_phone);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      setState(() => _otpSent = true);
      _showMessage('Verification code sent to +91 $_phone');
    } else {
      _showMessage(result['message'] ?? 'Could not send code.', isError: true);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Enter the 6-digit code.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    final result = await ApiService().verifyOtp(_phone, code);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      _goHome();
    } else {
      _showMessage(result['message'] ?? 'Verification failed.', isError: true);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isGoogleLoading = true);
    final result = await ApiService().googleLogin();
    if (!mounted) return;
    setState(() => _isGoogleLoading = false);

    if (result['success'] == true) {
      _goHome();
    } else if (result['cancelled'] != true) {
      _showMessage(result['message'] ?? 'Google sign-in failed.', isError: true);
    }
  }

  void _goHome() {
    PresenceService().syncFromUser();
    FirebaseMessaging.instance
        .getToken()
        .then((token) {
          if (token != null) CallNotificationService().saveDeviceToken(token);
        })
        .catchError((_) {});
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const MainShellScreen(),
        transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  void _showApiSettingsModal() {
    final urlController = TextEditingController(text: AppConstants.apiBaseUrl);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Server settings', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'API base URL', prefixIcon: Icon(Icons.link_rounded)),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              onPressed: () async {
                await ApiService().setCustomBaseUrl(urlController.text.trim());
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _showMessage('Server updated');
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppConstants.surface,
      appBar: AppBar(
        shape: const Border(),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: AppConstants.textSecondary),
            tooltip: 'Server settings',
            onPressed: _showApiSettingsModal,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          children: [
            const SizedBox(height: AppSpacing.lg),
            const Align(alignment: Alignment.centerLeft, child: ClarityLogo(size: 48)),
            const SizedBox(height: AppSpacing.xl),
            Text(_otpSent ? 'Enter verification code' : 'Ank Talks for experts', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _otpSent
                  ? 'We sent a 6-digit code to +91 $_phone.'
                  : (_phoneMode
                        ? 'Sign in with the mobile number or Google account registered to your consultant account.'
                        : 'Sign in with the Google account (Gmail) registered to your consultant account.'),
              style: textTheme.bodyLarge?.copyWith(color: AppConstants.textSecondary, height: 1.4),
            ),
            const SizedBox(height: AppSpacing.xxl),

            if (!_phoneMode) ...[
              GoogleSignInButton(onPressed: _isLoading ? null : _signInWithGoogle, loading: _isGoogleLoading),
              const SizedBox(height: AppSpacing.sm),
              TextButton.icon(
                onPressed: _isLoading ? null : () => setState(() => _usePhone = true),
                icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                label: const Text('Sign in with mobile number'),
              ),
            ] else ...[
              if (!_otpSent)
                TextField(
                  controller: _phoneController,
                  enabled: !_isLoading,
                  autofocus: true,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: textTheme.titleMedium,
                  onSubmitted: (_) => _sendOtp(),
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    counterText: '',
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(left: 16, right: 8),
                      child: Text('+91', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                    prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                  ),
                )
              else
                TextField(
                  controller: _otpController,
                  enabled: !_isLoading,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  autofillHints: const [AutofillHints.oneTimeCode],
                  onSubmitted: (_) => _verifyOtp(),
                  style: textTheme.headlineSmall?.copyWith(letterSpacing: 12),
                  decoration: const InputDecoration(counterText: '', hintText: '••••••'),
                ),
              const SizedBox(height: AppSpacing.lg),

              ElevatedButton(
                onPressed: _isLoading ? null : (_otpSent ? _verifyOtp : _sendOtp),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(_otpSent ? 'Verify and sign in' : 'Send code'),
              ),

              if (_otpSent) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => setState(() {
                              _otpSent = false;
                              _otpController.clear();
                            }),
                      child: const Text('Change number'),
                    ),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () {
                              _otpController.clear();
                              _sendOtp();
                            },
                      child: const Text('Resend code'),
                    ),
                  ],
                ),
              ],
              if (!_otpSent) ...[
                const SizedBox(height: AppSpacing.md),
                GoogleSignInButton(onPressed: _isLoading ? null : _signInWithGoogle, loading: _isGoogleLoading),
              ],
            ],

            const SizedBox(height: AppSpacing.xl),
            // Register CTA
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConsultantRegistrationScreen())),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [AppConstants.primary.withValues(alpha: 0.12), AppConstants.primaryDark.withValues(alpha: 0.06)]),
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: AppConstants.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(color: AppConstants.primary.withValues(alpha: 0.2), shape: BoxShape.circle),
                      child: const Icon(Icons.person_add_alt_1_rounded, color: AppConstants.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('New expert? Apply here', style: TextStyle(color: AppConstants.textPrimary, fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text('Submit your application — approval takes 24–48 hrs', style: textTheme.bodySmall?.copyWith(height: 1.4)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppConstants.primary, size: 20),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
