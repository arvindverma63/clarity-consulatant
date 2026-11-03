import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';

final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  runApp(const ConnectCareEmployeeApp());
}

class ConnectCareEmployeeApp extends StatelessWidget {
  const ConnectCareEmployeeApp({super.key, this.testMode = false});

  final bool testMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ConnectCare Employee',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B68)),
        scaffoldBackgroundColor: const Color(0xFFF7FAF9),
        useMaterial3: true,
      ),
      home: testMode
          ? const Scaffold(
              body: Center(child: Text('ConnectCare Employee')),
            )
          : supabase.auth.currentSession == null
              ? const EmployeeAuthScreen()
              : const EmployeeStatusScreen(),
    );
  }
}

class EmployeeAuthScreen extends StatefulWidget {
  const EmployeeAuthScreen({super.key});

  @override
  State<EmployeeAuthScreen> createState() => _EmployeeAuthScreenState();
}

class _EmployeeAuthScreenState extends State<EmployeeAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _isRegister = true;
  bool _otpSent = false;
  bool _loading = false;
  String _category = 'General Consultation';

  final List<String> _categories = [
    'General Consultation',
    'Doctor',
    'Counsellor',
    'Fitness Coach',
    'Nutritionist',
    'Other',
  ];

  String get _phone => '+91${_phoneController.text.trim()}';

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      await supabase.auth.signInWithOtp(
        phone: _phone,
        shouldCreateUser: _isRegister,
        data: _isRegister
            ? {'display_name': _nameController.text.trim()}
            : null,
      );

      if (!mounted) return;

      setState(() => _otpSent = true);
      _message('OTP request successful. Enter your OTP.');
    } on AuthException catch (e) {
      _message(e.message);
    } catch (e) {
      _message('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();

    if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
      _message('Enter a valid 6-digit OTP.');
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await supabase.auth.verifyOTP(
        phone: _phone,
        token: otp,
        type: OtpType.sms,
      );

      if (response.user == null || response.session == null) {
        throw Exception('OTP verification failed.');
      }

      final userId = response.user!.id;

      final existingApplication = await supabase
          .from('employee_applications')
          .select('id')
          .eq('user_id', userId)
          .maybeSingle();

      if (_isRegister && existingApplication == null) {
        await supabase.from('employee_applications').insert({
          'user_id': userId,
          'full_name': _nameController.text.trim(),
          'category': _category,
          'status': 'pending',
        });
      }

      if (!_isRegister && existingApplication == null) {
        await supabase.auth.signOut();
        throw Exception(
          'No Employee application found. Please register first.',
        );
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const EmployeeStatusScreen()),
        (route) => false,
      );
    } on AuthException catch (e) {
      _message(e.message);
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ConnectCare Employee'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.health_and_safety_outlined,
                    size: 72,
                    color: Color(0xFF176B68),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isRegister ? 'Employee Registration' : 'Employee Login',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF173D3A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign in securely using your mobile number',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),

                  if (_isRegister) ...[
                    TextFormField(
                      controller: _nameController,
                      enabled: !_otpSent && !_loading,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (_isRegister &&
                            (value == null || value.trim().length < 2)) {
                          return 'Enter your full name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Professional Category',
                        prefixIcon: Icon(Icons.work_outline),
                        border: OutlineInputBorder(),
                      ),
                      items: _categories
                          .map(
                            (category) => DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            ),
                          )
                          .toList(),
                      onChanged: _otpSent || _loading
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _category = value);
                              }
                            },
                    ),
                    const SizedBox(height: 16),
                  ],

                  TextFormField(
                    controller: _phoneController,
                    enabled: !_otpSent && !_loading,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number',
                      hintText: '10-digit mobile number',
                      prefixText: '+91 ',
                      prefixIcon: Icon(Icons.phone_android),
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                    validator: (value) {
                      if (value == null ||
                          !RegExp(r'^[6-9][0-9]{9}$').hasMatch(value.trim())) {
                        return 'Enter a valid 10-digit mobile number';
                      }
                      return null;
                    },
                  ),

                  if (_otpSent) ...[
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Enter OTP',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _loading
                          ? null
                          : (_otpSent ? _verifyOtp : _sendOtp),
                      child: _loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_otpSent ? 'Verify OTP' : 'Send OTP'),
                    ),
                  ),

                  if (_otpSent)
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () {
                              _otpController.clear();
                              _sendOtp();
                            },
                      child: const Text('Resend OTP'),
                    ),

                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: _loading
                        ? null
                        : () {
                            setState(() {
                              _isRegister = !_isRegister;
                              _otpSent = false;
                              _otpController.clear();
                            });
                          },
                    child: Text(
                      _isRegister
                          ? 'Already registered? Login'
                          : 'New Employee? Register',
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmployeeStatusScreen extends StatefulWidget {
  const EmployeeStatusScreen({super.key});

  @override
  State<EmployeeStatusScreen> createState() => _EmployeeStatusScreenState();
}

class _EmployeeStatusScreenState extends State<EmployeeStatusScreen> {
  late Future<Map<String, dynamic>> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  Future<Map<String, dynamic>> _loadData() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      return {'application': null, 'professionalProfile': null};
    }

    final application = await supabase
        .from('employee_applications')
        .select('full_name, category, status')
        .eq('user_id', user.id)
        .maybeSingle();

    final professionalProfile = await supabase
        .from('professional_profiles')
        .select(
          'id, professional_category, bio, experience_years, verification_status',
        )
        .eq('user_id', user.id)
        .maybeSingle();

    return {
      'application': application,
      'professionalProfile': professionalProfile,
    };
  }

  void _refresh() {
    setState(() {
      _dataFuture = _loadData();
    });
  }

  Future<void> _logout() async {
    await supabase.auth.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const EmployeeAuthScreen()),
      (route) => false,
    );
  }

  Widget _statusMessage(
    IconData icon,
    String title,
    String message, {
    bool showRefresh = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 76, color: const Color(0xFF176B68)),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (showRefresh) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh Status'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Employee Account'),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _statusMessage(
              Icons.error_outline,
              'Unable to load your account',
              'Please check your connection and refresh.',
              showRefresh: true,
            );
          }

          final data = snapshot.data!;
          final application = data['application'] as Map<String, dynamic>?;
          final profile = data['professionalProfile'] as Map<String, dynamic>?;

          if (application == null) {
            return _statusMessage(
              Icons.person_search_outlined,
              'Employee Application Not Found',
              'Please log out and register as an Employee.',
            );
          }

          final name = application['full_name'] as String? ?? 'Employee';
          final category =
              application['category'] as String? ?? 'General Consultation';
          final applicationStatus =
              application['status'] as String? ?? 'pending';

          if (applicationStatus == 'rejected') {
            return _statusMessage(
              Icons.info_outline,
              'Employee Application Rejected',
              'Your employee application was not approved. Please contact support for further information.',
              showRefresh: true,
            );
          }

          if (profile == null) {
            return EmployeeVerificationForm(
              category: category,
              onSubmitted: _refresh,
            );
          }

          final verificationStatus =
              profile['verification_status'] as String? ?? 'pending';

          if (verificationStatus == 'verified') {
            return EmployeeDashboard(
              name: name,
              category: profile['professional_category'] as String? ?? category,
            );
          }

          if (verificationStatus == 'rejected') {
            return _statusMessage(
              Icons.info_outline,
              'Verification Not Completed',
              'Your professional profile was not verified. Please contact support for further information.',
              showRefresh: true,
            );
          }

          return _statusMessage(
            Icons.hourglass_top,
            'Verification Pending',
            'Hello $name!\n\nYour professional details have been submitted. Your dashboard will unlock after verification is completed.',
            showRefresh: true,
          );
        },
      ),
    );
  }
}

class EmployeeVerificationForm extends StatefulWidget {
  const EmployeeVerificationForm({
    super.key,
    required this.category,
    required this.onSubmitted,
  });

  final String category;
  final VoidCallback onSubmitted;

  @override
  State<EmployeeVerificationForm> createState() =>
      _EmployeeVerificationFormState();
}

class _EmployeeVerificationFormState extends State<EmployeeVerificationForm> {
  final _formKey = GlobalKey<FormState>();
  final _bioController = TextEditingController();
  final _experienceController = TextEditingController();

  bool _loading = false;

  @override
  void dispose() {
    _bioController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final user = supabase.auth.currentUser;

    if (user == null) {
      _message('Please login again.');
      return;
    }

    setState(() => _loading = true);

    try {
      await supabase.from('professional_profiles').insert({
        'user_id': user.id,
        'professional_category': widget.category,
        'bio': _bioController.text.trim(),
        'experience_years': int.parse(_experienceController.text.trim()),
        'verification_status': 'pending',
      });

      if (!mounted) return;

      _message('Professional details submitted successfully.');
      widget.onSubmitted();
    } on PostgrestException catch (e) {
      _message('Database error: ${e.message}');
    } catch (e) {
      _message('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 64,
                color: Color(0xFF176B68),
              ),
              const SizedBox(height: 18),
              const Text(
                'Professional Verification',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF173D3A),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Complete your professional profile to continue.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              TextFormField(
                initialValue: widget.category,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Professional Category',
                  prefixIcon: Icon(Icons.work_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _bioController,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Professional Bio',
                  hintText: 'Describe your professional experience...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().length < 20) {
                    return 'Please enter at least 20 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _experienceController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Experience (Years)',
                  hintText: 'Example: 2',
                  prefixIcon: Icon(Icons.work_history_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final years = int.tryParse(value ?? '');
                  if (years == null || years < 0 || years > 60) {
                    return 'Enter a valid experience between 0 and 60.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 26),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Submit Professional Details'),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Your verification status will remain pending until it is reviewed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

class EmployeeDashboard extends StatelessWidget {
  const EmployeeDashboard({super.key, required this.name, required this.category});
  final String name;
  final String category;

  @override
  Widget build(BuildContext context) {
    final firstName = name.trim().split(' ').first;
    final width = MediaQuery.sizeOf(context).width;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF176B68), Color(0xFF104B49)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.health_and_safety_outlined,
                            color: Colors.white, size: 30),
                        Spacer(),
                        Text('EMPLOYEE PORTAL',
                            style: TextStyle(color: Colors.white,
                                fontWeight: FontWeight.w700, fontSize: 11)),
                      ]),
                      const SizedBox(height: 26),
                      Text('Welcome back, $firstName',
                          style: const TextStyle(color: Colors.white,
                              fontSize: 27, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      const Text('Your ConnectCare workspace at a glance.',
                          style: TextStyle(color: Colors.white70)),
                      const SizedBox(height: 16),
                      Chip(
                        avatar: const Icon(Icons.work_outline, size: 17,
                            color: Color(0xFF176B68)),
                        label: Text(category),
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const Text('Your workspace',
                    style: TextStyle(fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF173D3A))),
                const SizedBox(height: 6),
                const Text('Quick access to your employee tools.',
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: width >= 900 ? 4 : 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: width < 380 ? 1.1 : 1.28,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: const [
                    _EmployeeFeatureCard(icon: Icons.chat_bubble_outline,
                        title: 'Messages', subtitle: 'Client conversations'),
                    _EmployeeFeatureCard(icon: Icons.calendar_month_outlined,
                        title: 'Appointments', subtitle: 'Your schedule'),
                    _EmployeeFeatureCard(icon: Icons.video_call_outlined,
                        title: 'Calls', subtitle: 'Audio and video sessions'),
                    _EmployeeFeatureCard(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Earnings', subtitle: 'Payout overview'),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4F2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: Color(0xFF176B68)),
                      SizedBox(width: 12),
                      Expanded(child: Text(
                        'These sections are visual placeholders until their services are connected. Your account and verification status are unchanged.',
                        style: TextStyle(color: Color(0xFF315B57), height: 1.4),
                      )),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmployeeFeatureCard extends StatelessWidget {
  const _EmployeeFeatureCard({required this.icon, required this.title,
      required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5ECEA)),
        boxShadow: [BoxShadow(
          color: const Color(0xFF173D3A).withAlpha(10),
          blurRadius: 16, offset: const Offset(0, 6),
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF4F2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF176B68), size: 24),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(
              color: Color(0xFF173D3A), fontWeight: FontWeight.w800,
              fontSize: 16,
            )),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(
                color: Colors.black54, fontSize: 12)),
            const SizedBox(height: 9),
            const Text('Coming soon', style: TextStyle(
              color: Color(0xFF176B68), fontWeight: FontWeight.w700,
              fontSize: 11,
            )),
          ]),
        ],
      ),
    );
  }
}