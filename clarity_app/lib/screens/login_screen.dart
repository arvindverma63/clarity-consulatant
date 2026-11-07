import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/call_notification_service.dart';
import '../widgets/clarity_logo.dart';
import 'main_shell_screen.dart';

/// Client sign-in: mobile number + SMS OTP, or continue as guest.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpSent = false;
  bool _isLoading = false;
  bool _isGuestLoading = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  bool get _busy => _isLoading || _isGuestLoading;

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
                color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.redAccent.shade700 : AppConstants.primaryDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _sendOtp() async {
    final phone = _phoneController.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      _showMessage('Enter a valid 10-digit mobile number.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    final result = await ApiService().sendOtp(phone);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      setState(() => _otpSent = true);
      _showMessage('OTP sent to +91 $phone');
    } else {
      _showMessage(result['message'] ?? 'Could not send OTP.', isError: true);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Enter the 6-digit OTP.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    final result = await ApiService().verifyOtp(
      _phoneController.text.trim(),
      code,
      expectedRole: 'client',
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      _goHome();
    } else {
      _showMessage(result['message'] ?? 'OTP verification failed.', isError: true);
    }
  }

  Future<void> _continueAsGuest() async {
    setState(() => _isGuestLoading = true);
    final result = await ApiService().guestLogin();
    if (!mounted) return;
    setState(() => _isGuestLoading = false);

    if (result['success'] == true) {
      _goHome();
    } else {
      _showMessage(result['message'] ?? 'Guest login failed.', isError: true);
    }
  }

  void _goHome() {
    FirebaseMessaging.instance.getToken().then((token) {
      if (token != null) CallNotificationService().saveDeviceToken(token);
    }).catchError((_) {});

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const MainShellScreen(),
        transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  void _changeNumber() {
    setState(() {
      _otpSent = false;
      _otpController.clear();
    });
  }

  void _showApiSettingsModal() {
    final urlController = TextEditingController(text: AppConstants.apiBaseUrl);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'API Base URL Configuration',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: urlController,
              decoration: const InputDecoration(
                labelText: 'Hostinger Backend Base URL',
                hintText: 'https://darkorange-mink-211762.hostingersite.com/backend',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.cloud_queue_rounded),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  await ApiService().setCustomBaseUrl(urlController.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Endpoint updated to: ${AppConstants.apiBaseUrl}')),
                    );
                  }
                },
                child: const Text('Save & Apply', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    required Widget prefixIcon,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      prefixText: prefixText,
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppConstants.primary, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded, color: AppConstants.textSecondary),
            tooltip: 'Server Settings',
            onPressed: _showApiSettingsModal,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: ClarityLogo(
                      size: 72,
                      showText: true,
                      subtitle: 'Client Portal • Live Video Advisory',
                    ),
                  ),
                  const SizedBox(height: 32),

                  Text(
                    _otpSent ? 'Enter verification code' : 'Sign in with your mobile number',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppConstants.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _otpSent
                        ? 'We sent a 6-digit code to +91 ${_phoneController.text.trim()}'
                        : 'We will send you a one-time password by SMS.',
                    style: const TextStyle(color: AppConstants.textSecondary),
                  ),
                  const SizedBox(height: 20),

                  TextField(
                    controller: _phoneController,
                    enabled: !_otpSent && !_busy,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _fieldDecoration(
                      label: 'Mobile Number',
                      hint: '98765 43210',
                      prefixIcon: const Icon(Icons.phone_iphone_rounded),
                      prefixText: '+91 ',
                    ),
                  ),

                  if (_otpSent) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _otpController,
                      enabled: !_busy,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      autofillHints: const [AutofillHints.oneTimeCode],
                      style: const TextStyle(fontSize: 20, letterSpacing: 8, fontWeight: FontWeight.w700),
                      decoration: _fieldDecoration(
                        label: 'OTP',
                        prefixIcon: const Icon(Icons.sms_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _busy ? null : (_otpSent ? _verifyOtp : _sendOtp),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 2,
                        shadowColor: AppConstants.primary.withValues(alpha: 0.4),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                            )
                          : Text(
                              _otpSent ? 'Verify & Continue' : 'Send OTP',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                            ),
                    ),
                  ),

                  if (_otpSent)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _busy ? null : _changeNumber,
                            child: const Text('Change number'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    _otpController.clear();
                                    _sendOtp();
                                  },
                            child: const Text('Resend OTP'),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('or', style: TextStyle(color: AppConstants.textSecondary)),
                      ),
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _continueAsGuest,
                      icon: _isGuestLoading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.person_outline_rounded),
                      label: const Text(
                        'Continue as Guest',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppConstants.primary,
                        side: BorderSide(color: AppConstants.primary.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
