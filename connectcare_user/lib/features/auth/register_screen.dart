import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';
import '../home/home_dashboard_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _gmailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _otpSent = false;
  bool _isLoading = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  bool _isValidIndianMobile(String phone) {
    return RegExp(r'^[6-9]\d{9}$').hasMatch(phone);
  }

  bool _isValidGmail(String email) {
    return RegExp(r'^[a-zA-Z0-9._%+-]+@gmail\.com$', caseSensitive: false)
        .hasMatch(email);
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

  Future<void> _sendOtp() async {
    final String phone = _phoneCtrl.text.trim();
    final String gmail = _gmailCtrl.text.trim().toLowerCase();
    final String password = _passCtrl.text.trim();

    if (!_isValidIndianMobile(phone)) {
      _showMsg('Enter a valid 10-digit genuine mobile number (starting with 6-9).', isError: true);
      return;
    }
    if (!_isValidGmail(gmail)) {
      _showMsg('Please enter a valid @gmail.com address.', isError: true);
      return;
    }
    if (password.length < 6) {
      _showMsg('Create a strong password (minimum 6 characters).', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final dynamic res = await ApiService.post(ApiEndpoints.sendOtp, <String, dynamic>{
        'phone': '+91$phone',
        'mobile': phone,
        'email': gmail,
        'purpose': 'register',
      });

      if (!mounted) return;

      if (res is Map && (res['status'] == 'success' || res['otp_sent'] == true)) {
        setState(() => _otpSent = true);
        _startResendCooldown();
        _showMsg('OTP sent to +91 $phone. Please verify to complete registration.');
      } else {
        final String err = (res is Map ? res['message'] : null)?.toString() ??
            'Unable to send OTP. Mobile number may already be registered.';
        _showMsg(err, isError: true);
      }
    } catch (e) {
      if (mounted) {
        _showMsg('Network error while sending OTP. Please try again.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtpAndRegister() async {
    final String phone = _phoneCtrl.text.trim();
    final String gmail = _gmailCtrl.text.trim().toLowerCase();
    final String password = _passCtrl.text.trim();
    final String otp = _otpCtrl.text.trim();

    if (otp.length < 4) {
      _showMsg('Please enter the valid OTP received on your mobile.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Verify OTP via API
      final dynamic verifyRes = await ApiService.post(ApiEndpoints.verifyOtp, <String, dynamic>{
        'phone': '+91$phone',
        'mobile': phone,
        'otp': otp,
      });

      if (!mounted) return;

      final bool verified = verifyRes is Map &&
          (verifyRes['status'] == 'success' || verifyRes['verified'] == true);

      if (!verified) {
        final String err = (verifyRes is Map ? verifyRes['message'] : null)?.toString() ??
            'Invalid or expired OTP. Please check and try again.';
        _showMsg(err, isError: true);
        setState(() => _isLoading = false);
        return;
      }

      // 2. Complete User Registration after Genuine Mobile Verification
      final dynamic regRes = await ApiService.post(ApiEndpoints.register, <String, dynamic>{
        'phone': '+91$phone',
        'mobile': phone,
        'email': gmail,
        'password': password,
        'otp': otp,
        'is_phone_verified': 1,
      });

      if (!mounted) return;

      if (regRes is Map && (regRes['status'] == 'success' || regRes['token'] != null)) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', true);
        if (regRes['token'] != null) {
          await prefs.setString('auth_token', regRes['token'].toString());
        }
        await prefs.setString('user_phone', '+91 $phone');
        await prefs.setString('user_email', gmail);
        if (regRes['user'] is Map && regRes['user']['id'] != null) {
          await prefs.setString('user_id', regRes['user']['id'].toString());
        }

        if (!mounted) return;
        _showMsg('Mobile verified & account created successfully!');
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeDashboardScreen()),
              (route) => false,
        );
      } else {
        final String err = (regRes is Map ? regRes['message'] : null)?.toString() ??
            'Registration failed. Please try again.';
        _showMsg(err, isError: true);
      }
    } catch (e) {
      if (mounted) {
        _showMsg('Verification error. Please check your internet connection.', isError: true);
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
    _gmailCtrl.dispose();
    _passCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Create Account'),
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
                'Verify Genuine Mobile',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Register with your active mobile number, Gmail, and a new password. OTP verification is mandatory.',
                style: TextStyle(fontSize: 13, color: AppColors.textGrey),
              ),
              const SizedBox(height: 24),

              // Mobile Number
              const Text('Mobile Number', style: TextStyle(fontWeight: FontWeight.w600)),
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
                  suffixIcon: _otpSent
                      ? TextButton(
                    onPressed: () => setState(() {
                      _otpSent = false;
                      _otpCtrl.clear();
                    }),
                    child: const Text('Change'),
                  )
                      : null,
                  filled: true,
                  fillColor: AppColors.cardWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Gmail Field
              const Text('Gmail Address', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: _gmailCtrl,
                enabled: !_otpSent,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'example@gmail.com',
                  prefixIcon: const Icon(Icons.email_outlined, color: AppColors.primaryBlue),
                  filled: true,
                  fillColor: AppColors.cardWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Create New Password
              const Text('Create New Password', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: _passCtrl,
                enabled: !_otpSent,
                obscureText: _obscurePass,
                decoration: InputDecoration(
                  hintText: 'Minimum 6 characters',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppColors.primaryBlue),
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

              // OTP Section (Revealed after Send OTP)
              if (_otpSent) ...[
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Enter Mobile OTP',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          _resendSeconds > 0
                              ? Text(
                            'Resend in ${_resendSeconds}s',
                            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                          )
                              : GestureDetector(
                            onTap: _isLoading ? null : _sendOtp,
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
                      const SizedBox(height: 10),
                      TextField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 8,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: '------',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // Action Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _otpSent ? AppColors.secondaryTeal : AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isLoading
                      ? null
                      : (_otpSent ? _verifyOtpAndRegister : _sendOtp),
                  child: _isLoading
                      ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                      : Text(
                    _otpSent ? 'Verify OTP & Complete Registration' : 'Send OTP to Verify Mobile',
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