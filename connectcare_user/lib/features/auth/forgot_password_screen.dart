import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String initialPhone;

  const ForgotPasswordScreen({super.key, this.initialPhone = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _phoneCtrl;
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _newPassCtrl = TextEditingController();

  bool _otpSent = false;
  bool _obscurePass = true;
  bool _isLoading = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
  }

  bool _isValidIndianMobile(String phone) {
    return RegExp(r'^[6-9]\d{9}$').hasMatch(phone);
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendResetOtp() async {
    final String phone = _phoneCtrl.text.trim();
    if (!_isValidIndianMobile(phone)) {
      _showMsg('Enter your registered 10-digit mobile number.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final dynamic res = await ApiService.post(ApiEndpoints.sendOtp, <String, dynamic>{
        'phone': '+91$phone',
        'mobile': phone,
        'purpose': 'forgot_password',
      });

      if (!mounted) return;

      if (res is Map && (res['status'] == 'success' || res['otp_sent'] == true)) {
        setState(() => _otpSent = true);
        _startResendCooldown();
        _showMsg('OTP sent to +91 $phone via Twilio Verify.');
      } else {
        final String err = (res is Map ? res['message'] : null)?.toString() ??
            'Mobile number not registered or unable to send OTP.';
        _showMsg(err, isError: true);
      }
    } catch (_) {
      if (mounted) {
        _showMsg('Network error. Please try again.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyAndResetPassword() async {
    final String phone = _phoneCtrl.text.trim();
    final String otp = _otpCtrl.text.trim();
    final String newPass = _newPassCtrl.text.trim();

    if (otp.length < 4) {
      _showMsg('Enter the valid OTP received on your mobile.', isError: true);
      return;
    }
    if (newPass.length < 6) {
      _showMsg('New password must be at least 6 characters.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final dynamic res = await ApiService.post(ApiEndpoints.resetPassword, <String, dynamic>{
        'phone': '+91$phone',
        'mobile': phone,
        'otp': otp,
        'new_password': newPass,
      });

      if (!mounted) return;

      if (res is Map && res['status'] == 'success') {
        _showMsg('Password reset successfully! Please login with your new password.');
        Navigator.of(context).pop();
      } else {
        final String err = (res is Map ? res['message'] : null)?.toString() ??
            'Invalid OTP or password reset failed.';
        _showMsg(err, isError: true);
      }
    } catch (_) {
      if (mounted) {
        _showMsg('Server error while resetting password.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMsg(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.errorRed : AppColors.successGreen,
      ),
    );
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Reset Password'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Forgot Password?',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textDark),
              ),
              const SizedBox(height: 6),
              const Text(
                'Verify your registered mobile number via OTP to set a new password.',
                style: TextStyle(fontSize: 13, color: AppColors.textGrey),
              ),
              const SizedBox(height: 24),

              const Text('Registered Mobile Number', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneCtrl,
                enabled: !_otpSent,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '10-digit mobile number',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    child: Text(
                      '+91',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  filled: true,
                  fillColor: AppColors.cardWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),

              if (_otpSent) ...[
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Enter Mobile OTP', style: TextStyle(fontWeight: FontWeight.w600)),
                    _resendSeconds > 0
                        ? Text(
                      'Resend in ${_resendSeconds}s',
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                    )
                        : GestureDetector(
                      onTap: _isLoading ? null : _sendResetOtp,
                      child: const Text(
                        'Resend OTP',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '6-digit OTP',
                    prefixIcon: const Icon(Icons.sms_outlined, color: AppColors.primaryBlue),
                    filled: true,
                    fillColor: AppColors.cardWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderLight),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('New Password', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: _newPassCtrl,
                  obscureText: _obscurePass,
                  decoration: InputDecoration(
                    hintText: 'Create new password (min 6 chars)',
                    prefixIcon: const Icon(Icons.lock_reset_rounded, color: AppColors.primaryBlue),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppColors.textGrey,
                      ),
                      onPressed: () => setState(() => _obscurePass = !_obscurePass),
                    ),
                    filled: true,
                    fillColor: AppColors.cardWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderLight),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _otpSent ? AppColors.secondaryTeal : AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _isLoading
                      ? null
                      : (_otpSent ? _verifyAndResetPassword : _sendResetOtp),
                  child: _isLoading
                      ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                      : Text(
                    _otpSent ? 'Verify OTP & Update Password' : 'Send OTP',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}