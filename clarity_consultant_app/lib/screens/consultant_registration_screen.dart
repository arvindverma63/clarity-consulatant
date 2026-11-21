import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../constants.dart';
import '../services/api_service.dart';

class ConsultantRegistrationScreen extends StatefulWidget {
  const ConsultantRegistrationScreen({super.key});

  @override
  State<ConsultantRegistrationScreen> createState() => _ConsultantRegistrationScreenState();
}

class _ConsultantRegistrationScreenState extends State<ConsultantRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl     = TextEditingController();
  final _phoneCtrl    = TextEditingController();
  final _emailCtrl    = TextEditingController();
  final _aadharCtrl   = TextEditingController();
  final _titleCtrl    = TextEditingController();
  final _bioCtrl      = TextEditingController();
  final _rateCtrl     = TextEditingController();
  final _expCtrl      = TextEditingController();
  final _langCtrl     = TextEditingController();

  String _category = 'Technology';
  File? _selfie;
  bool _loading = false;
  bool _submitted = false;
  String? _errorMsg;

  static const _categories = [
    'Technology', 'Healthcare', 'Legal', 'Finance', 'Career',
    'Business', 'Education', 'Fitness', 'Astrology', 'Other',
  ];

  @override
  void dispose() {
    for (final c in [_nameCtrl,_phoneCtrl,_emailCtrl,_aadharCtrl,_titleCtrl,_bioCtrl,_rateCtrl,_expCtrl,_langCtrl]) c.dispose();
    super.dispose();
  }

  Future<void> _captureSelfie() async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.camera, imageQuality: 75, maxWidth: 800);
    if (img != null) setState(() => _selfie = File(img.path));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selfie == null) {
      setState(() => _errorMsg = 'A live selfie is required for verification.');
      return;
    }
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
        'hourly_rate':      _rateCtrl.text.trim(),
        'experience_years': _expCtrl.text.trim().isEmpty ? '0' : _expCtrl.text.trim(),
        'languages':        _langCtrl.text.trim(),
      });
      req.files.add(await http.MultipartFile.fromPath('selfie', _selfie!.path));
      final res = await req.send();
      final body = jsonDecode(await res.stream.bytesToString());
      if (res.statusCode == 200 || body['success'] == true) {
        setState(() => _submitted = true);
      } else {
        setState(() => _errorMsg = body['message'] ?? 'Submission failed. Please try again.');
      }
    } catch (e) {
      setState(() => _errorMsg = 'Network error: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) return _buildSuccessScreen();
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        backgroundColor: AppConstants.surface,
        foregroundColor: AppConstants.textPrimary,
        elevation: 0,
        title: const Text('Apply as Consultant', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppConstants.primary.withValues(alpha: 0.15), AppConstants.primaryDark.withValues(alpha: 0.08)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppConstants.primary.withValues(alpha: 0.3)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Join as an Expert', style: TextStyle(color: AppConstants.primary, fontSize: 18, fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('Fill in your details. Our team reviews every application within 24–48 hours.', style: TextStyle(color: AppConstants.textSecondary, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Live selfie
            _sectionLabel('Live Selfie (Required)'),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _captureSelfie,
              child: Container(
                height: 160,
                decoration: BoxDecoration(
                  color: AppConstants.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _selfie == null ? AppConstants.border : AppConstants.primary, width: _selfie == null ? 1 : 2),
                ),
                child: _selfie != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Stack(children: [
                          Positioned.fill(child: Image.file(_selfie!, fit: BoxFit.cover)),
                          Positioned(top: 8, right: 8, child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                            child: const Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.camera_alt_rounded, color: Colors.white, size: 13),
                              SizedBox(width: 4),
                              Text('Retake', style: TextStyle(color: Colors.white, fontSize: 11)),
                            ]),
                          )),
                        ]),
                      )
                    : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.camera_front_rounded, size: 42, color: AppConstants.textMuted),
                        const SizedBox(height: 8),
                        Text('Tap to take a selfie', style: TextStyle(color: AppConstants.textSecondary, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text('Used for identity verification', style: TextStyle(color: AppConstants.textMuted, fontSize: 11)),
                      ]),
              ),
            ),
            const SizedBox(height: 20),

            // Personal info
            _sectionLabel('Personal Information'),
            const SizedBox(height: 8),
            _field(_nameCtrl, 'Full name', Icons.person_outline_rounded, validator: (v) => v!.trim().length < 2 ? 'Enter your full name' : null),
            const SizedBox(height: 12),
            _field(_phoneCtrl, 'Mobile number (10-digit)', Icons.phone_outlined,
              inputType: TextInputType.phone,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch(v!.trim()) ? null : 'Enter a valid 10-digit number'),
            const SizedBox(height: 12),
            _field(_emailCtrl, 'Email address', Icons.email_outlined, inputType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                return RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(v.trim()) ? null : 'Enter a valid email';
              }),
            const SizedBox(height: 12),
            _field(_aadharCtrl, 'Aadhar card number (12 digits)', Icons.credit_card_rounded,
              inputType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
              validator: (v) {
                if (v == null || v.isEmpty) return null;
                return v.length == 12 ? null : 'Aadhar must be 12 digits';
              }),
            const SizedBox(height: 20),

            // Professional info
            _sectionLabel('Professional Details'),
            const SizedBox(height: 8),
            _field(_titleCtrl, 'Professional title', Icons.work_outline_rounded, placeholder: 'e.g. Senior Tax Advisor',
              validator: (v) => v!.trim().isEmpty ? 'Enter your title' : null),
            const SizedBox(height: 12),
            // Category dropdown
            Container(
              decoration: BoxDecoration(color: AppConstants.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppConstants.border)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: DropdownButtonFormField<String>(
                value: _category,
                dropdownColor: AppConstants.surface,
                style: const TextStyle(color: AppConstants.textPrimary, fontSize: 15),
                decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 14)),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppConstants.textMuted),
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _category = v!),
              ),
            ),
            const SizedBox(height: 12),
            _field(_rateCtrl, 'Hourly rate (₹)', Icons.currency_rupee_rounded,
              inputType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) => (int.tryParse(v ?? '') ?? 0) >= 1 ? null : 'Enter a valid rate'),
            const SizedBox(height: 12),
            _field(_expCtrl, 'Years of experience', Icons.timeline_rounded,
              inputType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)]),
            const SizedBox(height: 12),
            _field(_langCtrl, 'Languages spoken', Icons.language_rounded, placeholder: 'e.g. Hindi, English, Tamil'),
            const SizedBox(height: 12),
            // Bio
            Container(
              decoration: BoxDecoration(color: AppConstants.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppConstants.border)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: TextFormField(
                controller: _bioCtrl,
                maxLines: 4,
                style: const TextStyle(color: AppConstants.textPrimary, fontSize: 15),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write a short bio about your expertise…',
                  hintStyle: TextStyle(color: AppConstants.textMuted, fontSize: 14),
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
                validator: (v) => v!.trim().length < 10 ? 'Write at least 10 characters' : null,
              ),
            ),

            // Error message
            if (_errorMsg != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: AppConstants.callHangup.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10), border: Border.all(color: AppConstants.callHangup.withValues(alpha: 0.3))),
                child: Text(_errorMsg!, style: const TextStyle(color: AppConstants.callHangup, fontSize: 13)),
              ),
            ],

            const SizedBox(height: 28),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: _loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Submit Application', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Already approved? Sign in', style: TextStyle(color: AppConstants.textSecondary, fontSize: 13)),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessScreen() {
    return Scaffold(
      backgroundColor: AppConstants.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80, height: 80,
                  decoration: BoxDecoration(color: AppConstants.primary.withValues(alpha: 0.15), shape: BoxShape.circle),
                  child: const Icon(Icons.check_circle_rounded, color: AppConstants.primary, size: 46),
                ),
                const SizedBox(height: 24),
                const Text('Application Submitted!', style: TextStyle(color: AppConstants.textPrimary, fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text(
                  'Our team will review your application within 24–48 hours. You\'ll receive an SMS once your account is approved.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppConstants.textSecondary, fontSize: 14, height: 1.6),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pushReplacementNamed('/login'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppConstants.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 0),
                    child: const Text('Back to Sign In', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(text, style: const TextStyle(color: AppConstants.textSecondary, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6));

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    String? placeholder,
    TextInputType inputType = TextInputType.text,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(color: AppConstants.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppConstants.border)),
      child: TextFormField(
        controller: ctrl,
        keyboardType: inputType,
        inputFormatters: formatters,
        style: const TextStyle(color: AppConstants.textPrimary, fontSize: 15),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: AppConstants.textMuted, size: 20),
          hintText: placeholder ?? label,
          hintStyle: const TextStyle(color: AppConstants.textMuted, fontSize: 14),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        ),
        validator: validator,
      ),
    );
  }
}
