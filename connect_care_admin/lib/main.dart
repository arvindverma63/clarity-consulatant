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
  final TextEditingController searchController = TextEditingController();
  String searchQuery = '';
  String selectedStatus = 'all';

  List<Map<String, dynamic>> get filteredApplications {
    final query = searchQuery.trim().toLowerCase();

    return applications.where((application) {
      final name = application['full_name']?.toString().toLowerCase() ?? '';
      final category = application['category']?.toString().toLowerCase() ?? '';
      final status = application['status']?.toString() ?? 'pending';
      final matchesStatus =
          selectedStatus == 'all' || status == selectedStatus;
      final matchesQuery =
          query.isEmpty || name.contains(query) || category.contains(query);

      return matchesStatus && matchesQuery;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    loadApplications();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadApplications() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final result = await Supabase.instance.client
          .from('employee_applications')
          .select('id, user_id, full_name, category, status, created_at')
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

  Future<void> updateApplication(
    String id,
    String userId,
    String status,
  ) async {
    String? previousVerificationStatus;
    var profileWasUpdated = false;

    try {
      if (userId.isEmpty) {
        throw Exception('Employee account ID is missing.');
      }
      if (status != 'approved' && status != 'rejected') {
        throw Exception('Invalid application status.');
      }

      final client = Supabase.instance.client;
      final profile = await client
          .from('professional_profiles')
          .select('verification_status')
          .eq('user_id', userId)
          .maybeSingle();

      if (status == 'approved' && profile == null) {
        throw Exception(
          'Employee has not submitted professional details yet. Ask them to complete verification first.',
        );
      }

      previousVerificationStatus =
          profile?['verification_status']?.toString();

      if (profile != null) {
        final updatedProfile = await client
            .from('professional_profiles')
            .update({
              'verification_status':
                  status == 'approved' ? 'verified' : 'rejected',
            })
            .eq('user_id', userId)
            .select('user_id')
            .maybeSingle();

        if (updatedProfile == null) {
          throw Exception(
            'Professional profile was not updated. Check admin database permissions.',
          );
        }
        profileWasUpdated = true;
      }

      try {
        final updatedApplication = await client
            .from('employee_applications')
            .update({
              'status': status,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', id)
            .select('id')
            .maybeSingle();

        if (updatedApplication == null) {
          throw Exception(
            'Application was not updated. Check admin database permissions.',
          );
        }
      } catch (_) {
        if (profileWasUpdated && previousVerificationStatus != null) {
          await client
              .from('professional_profiles')
              .update({'verification_status': previousVerificationStatus})
              .eq('user_id', userId);
        }
        rethrow;
      }

      await loadApplications();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'approved'
                  ? 'Application and professional profile approved.'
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
    final visibleApplications = filteredApplications;
    final pendingCount = applications.where((a) => a['status'] == 'pending').length;
    final approvedCount = applications.where((a) => a['status'] == 'approved').length;
    final rejectedCount = applications.where((a) => a['status'] == 'rejected').length;

    Widget stat(String label, int value, IconData icon, Color color) =>
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value.toString(), style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800)),
                Text(label, style: const TextStyle(
                    color: Colors.black54, fontSize: 11)),
              ],
            )),
          ]),
        ));

    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('ConnectCare Admin',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(onPressed: loading ? null : loadApplications,
              icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
          IconButton(onPressed: logout, icon: const Icon(Icons.logout),
              tooltip: 'Logout'),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadApplications,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1150),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF176B68), Color(0xFF104B49)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Overview', style: TextStyle(
                        color: Colors.white, fontSize: 25,
                        fontWeight: FontWeight.w800)),
                      SizedBox(height: 7),
                      Text('Review and manage employee applications.',
                          style: TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(builder: (context, constraints) {
                  final count = constraints.maxWidth >= 760 ? 4 : 2;
                  return GridView.count(
                    crossAxisCount: count,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: count == 4 ? 1.8 : 1.65,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      stat('Total', applications.length, Icons.groups_outlined,
                          const Color(0xFF176B68)),
                      stat('Pending', pendingCount, Icons.pending_actions,
                          const Color(0xFFB7791F)),
                      stat('Approved', approvedCount, Icons.check_circle_outline,
                          const Color(0xFF27845A)),
                      stat('Rejected', rejectedCount, Icons.cancel_outlined,
                          const Color(0xFFB94B4B)),
                    ],
                  );
                }),
                const SizedBox(height: 24),
                Row(children: [
                  const Expanded(child: Text('Employee applications',
                      style: TextStyle(fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF173D3A)))),
                  Text(
                    '${visibleApplications.length} shown / ${applications.length} total',
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                  controller: searchController,
                  onChanged: (value) => setState(() => searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Search by employee name or category',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searchQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              searchController.clear();
                              setState(() => searchQuery = '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ('all', 'All'),
                    ('pending', 'Pending'),
                    ('approved', 'Approved'),
                    ('rejected', 'Rejected'),
                  ].map((filter) {
                    final selected = selectedStatus == filter.$1;
                    return ChoiceChip(
                      label: Text(filter.$2),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => selectedStatus = filter.$1),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                if (loading)
                  const Padding(padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()))
                else if (error != null)
                  Card(child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(children: [
                      const Text('Applications could not be loaded'),
                      const SizedBox(height: 8),
                      Text(error!, textAlign: TextAlign.center),
                      TextButton.icon(onPressed: loadApplications,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try again')),
                    ]),
                  ))
                else if (applications.isEmpty)
                  const Card(child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Column(children: [
                      Icon(Icons.inbox_outlined, size: 42,
                          color: Color(0xFF176B68)),
                      SizedBox(height: 10),
                      Text('No applications yet',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      SizedBox(height: 5),
                      Text('New employee requests will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54)),
                    ]),
                  ))
                else if (visibleApplications.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(Icons.search_off, size: 38,
                              color: Color(0xFF176B68)),
                          const SizedBox(height: 10),
                          const Text(
                            'No matching applications',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Try another name or choose a different status filter.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.black54),
                          ),
                          TextButton(
                            onPressed: () {
                              searchController.clear();
                              setState(() {
                                searchQuery = '';
                                selectedStatus = 'all';
                              });
                            },
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...visibleApplications.map((application) {
                    final id = application['id'].toString();
                    final userId = application['user_id']?.toString() ?? '';
                    final name = application['full_name']?.toString() ?? '';
                    final category = application['category']?.toString() ?? '';
                    final status = application['status']?.toString() ?? 'pending';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              CircleAvatar(
                                backgroundColor: const Color(0xFFEAF4F2),
                                child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFF176B68),
                                      fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16)),
                                  const SizedBox(height: 3),
                                  Text(category, style: const TextStyle(
                                      color: Colors.black54)),
                                ],
                              )),
                              Chip(
                                label: Text(status.toUpperCase()),
                                backgroundColor: statusColor(status).withAlpha(24),
                                labelStyle: TextStyle(
                                  color: statusColor(status),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ]),
                            if (status == 'pending') ...[
                              const SizedBox(height: 14),
                              Wrap(spacing: 10, runSpacing: 8, children: [
                                FilledButton.icon(
                                  onPressed: () => updateApplication(id, userId, 'approved'),
                                  icon: const Icon(Icons.check, size: 18),
                                  label: const Text('Approve'),
                                  style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF176B68)),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => updateApplication(id, userId, 'rejected'),
                                  icon: const Icon(Icons.close, size: 18),
                                  label: const Text('Reject'),
                                ),
                              ]),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}