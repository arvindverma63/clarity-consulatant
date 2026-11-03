import 'dart:async';
import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../widgets/clarity_logo.dart';
import 'call_history_screen.dart';
import 'login_screen.dart';

class ConsultantDashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ConsultantDashboardScreen({super.key, this.onOpenDrawer});

  @override
  State<ConsultantDashboardScreen> createState() => _ConsultantDashboardScreenState();
}

class _ConsultantDashboardScreenState extends State<ConsultantDashboardScreen> {
  Timer? _incomingCallTimer;
  bool _isOnline = true;
  List<CallSessionModel> _recentCalls = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final user = ApiService().currentUser;
    _isOnline = user?.isOnline ?? true;
    _loadDashboardData();
  }

  @override
  void dispose() {
    _incomingCallTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    final history = await ApiService().getCallHistory();
    if (mounted) {
      final user = ApiService().currentUser;
      setState(() {
        _recentCalls = history;
        if (user != null) _isOnline = user.isOnline;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleLogout() async {
    await ApiService().logout();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, _, __) => const LoginScreen(),
          transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;
    final totalEarnings = _recentCalls.fold<double>(0.0, (sum, item) => sum + item.totalCost);

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded, color: AppConstants.textPrimary, size: 26),
                tooltip: 'Navigation Menu',
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: const Row(
          children: [
            ClarityLogo(size: 28),
            SizedBox(width: 8),
            Text(
              'CONSULTANT STUDIO',
              style: TextStyle(
                color: AppConstants.textPrimary,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                fontSize: 14,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded, color: AppConstants.textPrimary),
            tooltip: 'Call Logs',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CallHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppConstants.textSecondary),
            tooltip: 'Sign Out',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppConstants.primary,
        onRefresh: _loadDashboardData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Consultant Status Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppConstants.primary.withValues(alpha: 0.1),
                      backgroundImage: user?.avatar != null ? NetworkImage(user!.avatar!) : null,
                      child: user?.avatar == null ? const Icon(Icons.person, size: 28, color: AppConstants.primary) : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Consultant',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                          Text(
                            user?.title ?? 'Specialist Advisor',
                            style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    // Online Toggle Switch
                    Column(
                      children: [
                        Switch.adaptive(
                          value: _isOnline,
                          activeTrackColor: AppConstants.callOnline,
                          onChanged: (val) async {
                            final messenger = ScaffoldMessenger.of(context);
                            setState(() => _isOnline = val);
                            await ApiService().updateOnlineStatus(val);
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(val ? 'You are now LIVE and accepting client calls' : 'You are now AWAY (Offline)'),
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                        ),
                        Text(
                          _isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _isOnline ? AppConstants.callOnline : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Listening Banner
              if (_isOnline)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppConstants.callOnline.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppConstants.callOnline.withValues(alpha: 0.25)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi_calling_3_rounded, color: AppConstants.callOnline, size: 22),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Your studio is live! Incoming client calls will ring automatically.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Earnings & Stats Grid
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Total Earned',
                      '₹${totalEarnings.toStringAsFixed(2)}',
                      Icons.account_balance_wallet_rounded,
                      AppConstants.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'Consultations',
                      _recentCalls.length.toString(),
                      Icons.videocam_rounded,
                      AppConstants.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Recent Consultations Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Consultations',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CallHistoryScreen()),
                      );
                    },
                    child: const Text('View All'),
                  )
                ],
              ),
              const SizedBox(height: 8),

              if (_isLoading)
                const Center(child: CircularProgressIndicator(color: AppConstants.primary))
              else if (_recentCalls.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.video_call_outlined, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      const Text(
                        'No consultation calls yet',
                        style: TextStyle(fontWeight: FontWeight.bold, color: AppConstants.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Keep your status Online to receive incoming consultations.',
                        style: TextStyle(fontSize: 12, color: Colors.black45),
                      ),
                    ],
                  ),
                )
              else
                ..._recentCalls.take(5).map((call) => _buildRecentCallItem(call)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentCallItem(CallSessionModel call) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundImage: call.peerAvatar != null ? NetworkImage(call.peerAvatar!) : null,
            child: call.peerAvatar == null ? const Icon(Icons.person) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  call.peerName ?? 'Client Consultation',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Text(
                  '${call.durationSeconds ~/ 60}m ${call.durationSeconds % 60}s • ${call.callType.toUpperCase()}',
                  style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            '+₹${call.totalCost.toStringAsFixed(2)}',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppConstants.callOnline,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
