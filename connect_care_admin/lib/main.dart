import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  runApp(const ConnectCareAdminApp());
}

class ConnectCareAdminApp extends StatelessWidget {
  const ConnectCareAdminApp({super.key, this.testMode = false});

  final bool testMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ConnectCare Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B68)),
        useMaterial3: true,
      ),
      home: testMode
          ? const Scaffold(body: Center(child: Text('ConnectCare Admin')))
          : const AdminGate(),
    );
  }
}

class AdminGate extends StatefulWidget {
  const AdminGate({super.key});

  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  bool loading = true;
  bool isAdmin = false;

  @override
  void initState() {
    super.initState();
    checkAdmin();
  }

  Future<void> checkAdmin() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      setState(() {
        isAdmin = false;
        loading = false;
      });
      return;
    }

    try {
      final profile = await client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();

      final allowed = profile?['role'] == 'admin';

      if (!allowed) await client.auth.signOut();

      if (mounted) {
        setState(() {
          isAdmin = allowed;
          loading = false;
        });
      }
    } catch (_) {
      await client.auth.signOut();
      if (mounted) {
        setState(() {
          isAdmin = false;
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return isAdmin ? const AdminDashboard() : const AdminLoginScreen();
  }
}

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final phoneController = TextEditingController();
  final otpController = TextEditingController();

  bool otpSent = false;
  bool loading = false;

  @override
  void dispose() {
    phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> sendOtp() async {
    final phone = phoneController.text.trim();

    if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(phone)) {
      showMessage('Valid 10-digit mobile number enter karein.');
      return;
    }

    setState(() => loading = true);

    try {
      await Supabase.instance.client.auth.signInWithOtp(
        phone: '+91$phone',
        shouldCreateUser: false,
      );
      setState(() => otpSent = true);
      showMessage('OTP bhej diya gaya hai.');
    } catch (e) {
      showMessage('OTP error: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> verifyOtp() async {
    setState(() => loading = true);

    try {
      final client = Supabase.instance.client;

      final response = await client.auth.verifyOTP(
        phone: '+91${phoneController.text.trim()}',
        token: otpController.text.trim(),
        type: OtpType.sms,
      );

      final user = response.user;
      if (user == null) throw Exception('OTP verification failed.');

      final profile = await client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();

      if (profile?['role'] != 'admin') {
        await client.auth.signOut();
        showMessage('Access denied: Ye account Admin nahi hai.');
        return;
      }

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AdminDashboard()),
        );
      }
    } catch (e) {
      showMessage('Login error: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ConnectCare Admin Login')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                const Icon(
                  Icons.admin_panel_settings,
                  size: 76,
                  color: Color(0xFF176B68),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: 'Admin mobile number',
                    prefixText: '+91 ',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (otpSent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: otpController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-digit OTP',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: loading ? null : (otpSent ? verifyOtp : sendOtp),
                    child: loading
                        ? const CircularProgressIndicator()
                        : Text(otpSent ? 'Verify OTP' : 'Send OTP'),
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

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> applications = [];

  @override
  void initState() {
    super.initState();
    loadApplications();
  }

  Future<void> loadApplications() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final result = await Supabase.instance.client
          .from('employee_applications')
          .select('id, full_name, category, status, created_at')
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          applications = List<Map<String, dynamic>>.from(result);
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
  }

  Future<void> updateApplication(String id, String status) async {
    try {
      await Supabase.instance.client
          .from('employee_applications')
          .update({
            'status': status,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id);

      await loadApplications();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'approved'
                  ? 'Application approved.'
                  : 'Application rejected.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Update failed: $e')));
      }
    }
  }

  Future<void> logout() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AdminGate()),
      (_) => false,
    );
  }

  Color statusColor(String status) {
    switch (status) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = applications
        .where((a) => a['status'] == 'pending')
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ConnectCare Admin'),
        actions: [
          IconButton(
            onPressed: loadApplications,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          IconButton(
            onPressed: logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadApplications,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.pending_actions,
                  color: Color(0xFF176B68),
                  size: 36,
                ),
                title: const Text('Pending Applications'),
                subtitle: const Text('Employee approval requests'),
                trailing: Text(
                  '$pendingCount',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Employee Applications',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text('Applications load nahi ho paayi.'),
                      const SizedBox(height: 8),
                      Text(error!, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: loadApplications,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            else if (applications.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Abhi koi application nahi hai.')),
                ),
              )
            else
              ...applications.map((application) {
                final id = application['id'].toString();
                final name = application['full_name']?.toString() ?? '';
                final category = application['category']?.toString() ?? '';
                final status = application['status']?.toString() ?? 'pending';

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text('Category: $category'),
                        const SizedBox(height: 8),
                        Chip(
                          label: Text(status.toUpperCase()),
                          backgroundColor: statusColor(status).withAlpha(35),
                          labelStyle: TextStyle(
                            color: statusColor(status),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (status == 'pending') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      updateApplication(id, 'approved'),
                                  icon: const Icon(Icons.check),
                                  label: const Text('Approve'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      updateApplication(id, 'rejected'),
                                  icon: const Icon(Icons.close),
                                  label: const Text('Reject'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
