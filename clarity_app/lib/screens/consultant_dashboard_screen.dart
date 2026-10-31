import 'dart:async';
import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import 'incoming_call_screen.dart';
import 'call_history_screen.dart';
import 'login_screen.dart';

class ConsultantDashboardScreen extends StatefulWidget {
  const ConsultantDashboardScreen({super.key});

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
    _loadDashboardData();
    _startIncomingCallListener();
  }

  @override
  void dispose() {
    _incomingCallTimer?.cancel();
    super.dispose();
  }

  void _startIncomingCallListener() {
    // Check incoming call every 2.5 seconds
    _incomingCallTimer = Timer.periodic(const Duration(milliseconds: 2500), (timer) async {
      if (!_isOnline) return;
      final incoming = await ApiService().checkIncomingCall();
      if (incoming != null && mounted) {
        timer.cancel();
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => IncomingCallScreen(callSession: incoming),
          ),
        );
        if (mounted) _startIncomingCallListener();
      }
    });
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    final history = await ApiService().getCallHistory();
    if (mounted) {
      setState(() {
        _recentCalls = history;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleLogout() async {
    await ApiService().logout();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;
    final totalEarnings = _recentCalls.fold<double>(0.0, (sum, item) => sum + item.totalCost);

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Text(
          'Consultant Studio',
          style: TextStyle(color: AppConstants.textPrimary, fontWeight: FontWeight.bold),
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
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundImage: user?.avatar != null ? NetworkImage(user!.avatar!) : null,
                      child: user?.avatar == null ? const Icon(Icons.person, size: 28) : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Consultant',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                          Text(
                            user?.title ?? 'Specialist',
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
                          activeTrackColor: const Color(0xFF10B981),
                          onChanged: (val) {
                            setState(() => _isOnline = val);
                          },
                        ),
                        Text(
                          _isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _isOnline ? const Color(0xFF10B981) : Colors.grey,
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
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi_calling_3_rounded, color: Color(0xFF10B981), size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Ready to receive video consultation calls from clients.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF047857),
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
                      '\$${totalEarnings.toStringAsFixed(2)}',
                      Icons.account_balance_wallet_outlined,
                      AppConstants.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'Sessions Completed',
                      _recentCalls.length.toString(),
                      Icons.video_camera_front_outlined,
                      AppConstants.secondaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Recent Consultations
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
                const Center(child: CircularProgressIndicator())
              else if (_recentCalls.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.video_call_outlined, size: 48, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'No consultation calls yet',
                        style: TextStyle(fontWeight: FontWeight.bold, color: AppConstants.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Keep your status Online to accept client calls',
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
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4)),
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
              fontSize: 20,
              fontWeight: FontWeight.bold,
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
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
            '+\$${call.totalCost.toStringAsFixed(2)}',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF10B981),
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
