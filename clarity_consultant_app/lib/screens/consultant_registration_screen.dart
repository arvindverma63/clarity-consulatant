import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../constants.dart';

class ConsultantRegistrationScreen extends StatefulWidget {
  const ConsultantRegistrationScreen({super.key});

  @override
  State<ConsultantRegistrationScreen> createState() => _ConsultantRegistrationScreenState();
}

class _ConsultantRegistrationScreenState extends State<ConsultantRegistrationScreen> {
  final _pageCtrl = PageController();
  int _step = 0;

  // Controllers
  final _nameCtrl  = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _aadharCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _bioCtrl   = TextEditingController();
  final _expCtrl   = TextEditingController();
  final _langCtrl  = TextEditingController();

  String _category = 'Technology';
  File? _selfie;
  bool _loading = false;
  bool _submitted = false;
  String? _errorMsg;

  // Saved application state
  String? _savedPhone;
  String? _appStatus; // 'pending' | 'approved' | 'rejected' | null
  bool _checkingStatus = false;

  static const _prefPhone  = 'reg_phone';
  static const _prefStatus = 'reg_status';

  @override
  void initState() {
    super.initState();
    _loadSavedApplication();
  }

  Future<void> _loadSavedApplication() async {
    final prefs = await SharedPreferences.getInstance();
    final phone  = prefs.getString(_prefPhone);
    final status = prefs.getString(_prefStatus);
    if (phone != null && status != null && status != 'rejected') {
      setState(() { _savedPhone = phone; _appStatus = status; });
    }
  }

  Future<void> _saveApplication(String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefPhone, phone);
    await prefs.setString(_prefStatus, 'pending');
    setState(() { _savedPhone = phone; _appStatus = 'pending'; });
  }

  Future<void> _clearApplication() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefPhone);
    await prefs.remove(_prefStatus);
    setState(() { _savedPhone = null; _appStatus = null; _submitted = false; _step = 0; _errorMsg = null; });
  }

  Future<void> _refreshStatus() async {
    if (_savedPhone == null) return;
    setState(() => _checkingStatus = true);
    try {
      final uri = Uri.parse('${AppConstants.apiBaseUrl}/api/consultants/application_status.php?phone=${Uri.encodeComponent(_savedPhone!)}');
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      final body = jsonDecode(res.body);
      if (body['success'] == true) {
        final status = body['data']['status'] as String? ?? 'not_found';
        if (status == 'not_found' || status == 'rejected') {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_prefStatus, status);
          if (status == 'rejected') {
            setState(() => _appStatus = 'rejected');
          } else {
            await _clearApplication();
          }
        } else {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_prefStatus, status);
          setState(() => _appStatus = status);
        }
      }
    } catch (_) {
      // Network error — keep showing waiting screen
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  static const _categories = [
    'Technology', 'Healthcare', 'Legal', 'Finance', 'Career',
    'Business', 'Education', 'Fitness', 'Astrology', 'Other',
  ];

  static const _steps = ['Personal', 'Professional', 'Selfie'];

  @override
  void dispose() {
    _pageCtrl.dispose();
    for (final c in [_nameCtrl,_phoneCtrl,_emailCtrl,_aadharCtrl,_titleCtrl,_bioCtrl,_expCtrl,_langCtrl]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _captureSelfie() async {
    final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 900);
    if (img != null) setState(() => _selfie = File(img.path));
  }

  void _goNext() {
    if (_step == 0) {
      // Validate step 0 fields
      final name  = _nameCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final aadhar = _aadharCtrl.text.replaceAll(RegExp(r'\D'), '');
      if (name.length < 2) { _showError('Enter your full name.'); return; }
      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) { _showError('Enter a valid 10-digit mobile number.'); return; }
      if (email.isNotEmpty && !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) { _showError('Enter a valid email address.'); return; }
      if (aadhar.isNotEmpty && aadhar.length != 12) {
        _showError('Aadhar number must be exactly 12 digits.');
        return;
      }
    } else if (_step == 1) {
      final title = _titleCtrl.text.trim();
      final bio   = _bioCtrl.text.trim();
      if (title.isEmpty) { _showError('Enter your professional title.'); return; }
      if (bio.length < 10) { _showError('Write at least 10 characters in your bio.'); return; }
    }
    setState(() { _errorMsg = null; _step++; });
    _pageCtrl.animateToPage(_step, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
  }

  void _goBack() {
    setState(() { _step--; _errorMsg = null; });
    _pageCtrl.animateToPage(_step, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
  }

  void _showError(String msg) => setState(() => _errorMsg = msg);

  Future<void> _submit() async {
    if (_selfie == null) { _showError('A selfie is required for identity verification.'); return; }
    setState(() { _loading = true; _errorMsg = null; });
    try {
      final uri = Uri.parse('${AppConstants.apiBaseUrl}/api/consultants/apply.php');
      final req = http.MultipartRequest('POST', uri);
      req.fields.addAll({
        'name':             _nameCtrl.text.trim(),
        'phone':            _phoneCtrl.text.trim(),
        'email':            _emailCtrl.text.trim(),
        'aadhar_number':    _aadharCtrl.text.replaceAll(RegExp(r'\D'), ''),
        'title':            _titleCtrl.text.trim(),
        'category':         _category,
        'bio':              _bioCtrl.text.trim(),
        'hourly_rate':      '0',
        'experience_years': _expCtrl.text.trim().isEmpty ? '0' : _expCtrl.text.trim(),
        'languages':        _langCtrl.text.trim(),
      });
      req.files.add(await http.MultipartFile.fromPath('selfie', _selfie!.path));
      final res  = await req.send();
      final body = jsonDecode(await res.stream.bytesToString());
      if (res.statusCode == 200 || body['success'] == true) {
        await _saveApplication(_phoneCtrl.text.trim());
        setState(() => _submitted = true);
      } else {
        _showError(body['message'] ?? 'Submission failed. Please try again.');
      }
    } catch (e) {
      _showError('Network error. Check your connection and try again.');
    } finally {
      setState(() => _loading = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_submitted || (_appStatus != null && _appStatus != 'rejected')) {
      return _buildWaitingScreen();
    }
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            _buildStepIndicator(),
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildStep0Personal(),
                  _buildStep1Professional(),
                  _buildStep2Selfie(),
                ],
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  // ── Top bar ───────────────────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0B0F19),
        border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            color: Colors.white,
            onPressed: _step > 0 ? _goBack : () => Navigator.of(context).pop(),
          ),
          const Expanded(
            child: Text('Join as an Expert', textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // ── Step indicator ────────────────────────────────────────────────────────
  Widget _buildStepIndicator() {
    return Container(
      color: const Color(0xFF0B0F19),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        children: List.generate(_steps.length, (i) {
          final done   = i < _step;
          final active = i == _step;
          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (i > 0)
                            Expanded(child: Container(height: 2, color: done ? AppConstants.primary : const Color(0xFF1E293B))),
                          Container(
                            width: 28, height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: done ? AppConstants.primary : (active ? AppConstants.primary.withValues(alpha: 0.15) : const Color(0xFF1E293B)),
                              border: Border.all(color: active ? AppConstants.primary : Colors.transparent, width: 2),
                            ),
                            child: Center(
                              child: done
                                  ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                                  : Text('${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? AppConstants.primary : const Color(0xFF64748B))),
                            ),
                          ),
                          if (i < _steps.length - 1)
                            Expanded(child: Container(height: 2, color: done ? AppConstants.primary : const Color(0xFF1E293B))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(_steps[i], style: TextStyle(fontSize: 10, fontWeight: active ? FontWeight.w700 : FontWeight.w400, color: active ? AppConstants.primary : const Color(0xFF64748B))),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ── Step 0: Personal ─────────────────────────────────────────────────────
  Widget _buildStep0Personal() {
    return _StepScroll(
      title: 'Personal Information',
      subtitle: 'Your basic details for account creation.',
      children: [
        _InputField(label: 'Full Name', icon: Icons.person_outline_rounded, controller: _nameCtrl, hint: 'e.g. Dr. Priya Sharma'),
        _InputField(label: 'Mobile Number', icon: Icons.phone_outlined, controller: _phoneCtrl, hint: '10-digit number', inputType: TextInputType.phone,
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)]),
        _InputField(label: 'Email Address', icon: Icons.email_outlined, controller: _emailCtrl, hint: 'optional', inputType: TextInputType.emailAddress),
        _InputField(label: 'Aadhar Card Number', icon: Icons.credit_card_rounded, controller: _aadharCtrl, hint: '12-digit Aadhar number',
          inputType: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)]),
      ],
    );
  }

  // ── Step 1: Professional ─────────────────────────────────────────────────
  Widget _buildStep1Professional() {
    return _StepScroll(
      title: 'Professional Details',
      subtitle: 'Tell clients about your expertise.',
      children: [
        _InputField(label: 'Professional Title', icon: Icons.work_outline_rounded, controller: _titleCtrl, hint: 'e.g. Senior Tax Advisor'),
        // Category dropdown
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Expertise Category', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(color: const Color(0xFF161F30), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF1E293B))),
              child: DropdownButtonFormField<String>(
                initialValue: _category,
                dropdownColor: const Color(0xFF161F30),
                style: const TextStyle(color: Colors.white, fontSize: 15),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B)),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.category_outlined, color: Color(0xFF64748B), size: 20),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                ),
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _category = v!),
              ),
            ),
          ],
        ),
        _InputField(label: 'Years of Experience', icon: Icons.timeline_rounded, controller: _expCtrl, hint: 'e.g. 8', inputType: TextInputType.number,
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)]),
        _InputField(label: 'Languages Spoken', icon: Icons.language_rounded, controller: _langCtrl, hint: 'e.g. Hindi, English, Tamil'),
        // Bio
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Professional Bio', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(color: const Color(0xFF161F30), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF1E293B))),
              child: TextFormField(
                controller: _bioCtrl,
                maxLines: 5,
                style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.5),
                decoration: const InputDecoration(
                  hintText: 'Describe your expertise, background and what clients can expect from a session…',
                  hintStyle: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(16),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Step 2: Selfie ────────────────────────────────────────────────────────
  Widget _buildStep2Selfie() {
    return _StepScroll(
      title: 'Identity Verification',
      subtitle: 'Take a clear selfie for KYC verification. Ensure good lighting.',
      children: [
        GestureDetector(
          onTap: _captureSelfie,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 320,
            decoration: BoxDecoration(
              color: const Color(0xFF161F30),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _selfie != null ? AppConstants.primary : const Color(0xFF283548),
                width: _selfie != null ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _selfie != null
                ? Stack(children: [
                    Positioned.fill(child: Image.file(_selfie!, fit: BoxFit.cover)),
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter,
                              colors: [Color(0xCC000000), Colors.transparent]),
                        ),
                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.camera_alt_rounded, color: Colors.white70, size: 16),
                          SizedBox(width: 6),
                          Text('Tap to retake', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500)),
                        ]),
                      ),
                    ),
                    Positioned(top: 12, right: 12,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: AppConstants.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
                      ),
                    ),
                  ])
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 80, height: 80,
                      decoration: BoxDecoration(color: AppConstants.primary.withValues(alpha: 0.1), shape: BoxShape.circle,
                          border: Border.all(color: AppConstants.primary.withValues(alpha: 0.3), width: 1.5)),
                      child: const Icon(Icons.camera_front_rounded, size: 36, color: AppConstants.primary),
                    ),
                    const SizedBox(height: 20),
                    const Text('Take a Selfie', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32),
                      child: Text('Face the camera directly\nin good lighting', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.5)),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      decoration: BoxDecoration(color: AppConstants.primary, borderRadius: BorderRadius.circular(30)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Text('Open Camera', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                      ]),
                    ),
                  ]),
          ),
        ),
        // Tips
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFF161F30), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            _tip(Icons.light_mode_outlined, 'Good lighting — avoid backlit or dark environments'),
            const SizedBox(height: 8),
            _tip(Icons.face_retouching_natural, 'No sunglasses, masks or filters'),
            const SizedBox(height: 8),
            _tip(Icons.lock_outline_rounded, 'Only used for KYC — never shown publicly'),
          ]),
        ),
      ],
    );
  }

  Widget _tip(IconData icon, String text) => Row(
    children: [
      Icon(icon, size: 15, color: AppConstants.primary),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12))),
    ],
  );

  // ── Bottom bar ────────────────────────────────────────────────────────────
  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: const BoxDecoration(
        color: Color(0xFF0B0F19),
        border: Border(top: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_errorMsg != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppConstants.callHangup.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppConstants.callHangup.withValues(alpha: 0.3)),
              ),
              child: Text(_errorMsg!, style: const TextStyle(color: AppConstants.callHangup, fontSize: 13)),
            ),
          Row(children: [
            if (_step > 0) ...[
              OutlinedButton(
                onPressed: _loading ? null : _goBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Color(0xFF283548)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.arrow_back_rounded, size: 16),
                  SizedBox(width: 6),
                  Text('Back'),
                ]),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: ElevatedButton(
                onPressed: _loading ? null : (_step < 2 ? _goNext : _submit),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  elevation: 0,
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(_step < 2 ? 'Continue' : 'Submit Application', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        if (_step < 2) ...[const SizedBox(width: 6), const Icon(Icons.arrow_forward_rounded, size: 16)],
                      ]),
              ),
            ),
          ]),
          if (_step == 0) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: const Text('Already approved? Sign in', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWaitingScreen() {
    final status = _appStatus ?? 'pending';
    final isApproved = status == 'approved';

    final iconData   = isApproved ? Icons.check_circle_rounded : Icons.hourglass_top_rounded;
    final iconColor  = isApproved ? AppConstants.primary : const Color(0xFFF59E0B);
    final title      = isApproved ? 'Application Approved!' : 'Application Under Review';
    final subtitle   = isApproved
        ? 'Your account is ready. Go back to the sign-in screen and log in with your registered mobile number.'
        : 'Our team is reviewing your details. This usually takes 24–48 hours. We\'ll notify you by SMS once approved.';

    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              // Top back button
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const Spacer(),
              // Icon pulse container
              Container(
                width: 100, height: 100,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: iconColor.withValues(alpha: 0.3), width: 2),
                ),
                child: Icon(iconData, color: iconColor, size: 54),
              ),
              const SizedBox(height: 28),
              Text(title, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Text(subtitle, textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14, height: 1.7)),
              const SizedBox(height: 32),
              // Phone chip
              if (_savedPhone != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFF161F30), borderRadius: BorderRadius.circular(30)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.phone_outlined, size: 15, color: Color(0xFF64748B)),
                    const SizedBox(width: 8),
                    Text('+91 ${_savedPhone!}', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
                  ]),
                ),
              const SizedBox(height: 40),
              // Check status button
              SizedBox(
                width: double.infinity, height: 52,
                child: ElevatedButton(
                  onPressed: _checkingStatus ? null : _refreshStatus,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: iconColor.withValues(alpha: 0.15),
                    foregroundColor: iconColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: iconColor.withValues(alpha: 0.4))),
                  ),
                  child: _checkingStatus
                      ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: iconColor))
                      : const Text('Check Status', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity, height: 52,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Back to Sign In', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 16),
              // Withdraw link
              GestureDetector(
                onTap: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color(0xFF161F30),
                      title: const Text('Withdraw Application?', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                      content: const Text('This will remove your saved application. You can re-apply anytime.', style: TextStyle(color: Color(0xFF94A3B8))),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Withdraw', style: TextStyle(color: Color(0xFFEF4444)))),
                      ],
                    ),
                  );
                  if (confirm == true) await _clearApplication();
                },
                child: const Text('Withdraw & apply again', style: TextStyle(color: Color(0xFF64748B), fontSize: 13, decoration: TextDecoration.underline)),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Shared sub-widgets ────────────────────────────────────────────────────

class _StepScroll extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  const _StepScroll({required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
        const SizedBox(height: 24),
        ...children.expand((w) => [w, const SizedBox(height: 14)]).toList()..removeLast(),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _InputField extends StatelessWidget {
  final String label;
  final IconData icon;
  final TextEditingController controller;
  final String hint;
  final TextInputType inputType;
  final List<TextInputFormatter>? formatters;

  const _InputField({
    required this.label,
    required this.icon,
    required this.controller,
    required this.hint,
    this.inputType = TextInputType.text,
    this.formatters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(color: const Color(0xFF161F30), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF1E293B))),
          child: TextFormField(
            controller: controller,
            keyboardType: inputType,
            inputFormatters: formatters,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 20),
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF4A5568), fontSize: 14),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            ),
          ),
        ),
      ],
    );
  }
}
