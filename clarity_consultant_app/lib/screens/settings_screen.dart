import 'package:flutter/material.dart';
import '../constants.dart';
import '../services/api_service.dart';
import 'consultant_earnings_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const SettingsScreen({super.key, this.onOpenDrawer});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _hdVideo = true;
  bool _noiseSuppression = true;
  bool _echoCancellation = true;
  bool _callVibration = true;
  bool _autoSpeaker = true;
  String _apiStatus = 'Checking...';

  @override
  void initState() {
    super.initState();
    _checkServerStatus();
  }

  Future<void> _checkServerStatus() async {
    setState(() => _apiStatus = 'Pinging Hostinger server...');
    try {
      final list = await ApiService().getConsultants();
      if (mounted) {
        setState(() => _apiStatus = 'Online • Connected (${list.length} consultants available)');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _apiStatus = 'Offline • Error reaching server');
      }
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out of your session?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ApiService().logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, _, __) => const LoginScreen(),
          transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
          transitionDuration: const Duration(milliseconds: 400),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded, color: Color(0xFF0F172A), size: 26),
                tooltip: 'Navigation Menu',
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: const Text(
          'Settings & Preferences',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        children: [
          // Section: Consultant Earnings & Payouts
          _buildSectionHeader('CONSULTATION EARNINGS & PAYOUTS'),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF10B981)),
              ),
              title: const Text('Earnings & Bank Payouts', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text('Track per-minute earnings & withdraw via UPI/Bank', style: TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ConsultantEarningsScreen()),
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // Section: Media & Video Quality
          _buildSectionHeader('VIDEO & AUDIO ENGINE'),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  value: _hdVideo,
                  activeTrackColor: const Color(0xFF0F766E),
                  title: const Text('Ultra HD Video (720p/1080p)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Adaptive bitrate WebRTC streaming', style: TextStyle(fontSize: 12)),
                  onChanged: (v) => setState(() => _hdVideo = v),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile.adaptive(
                  value: _noiseSuppression,
                  activeTrackColor: const Color(0xFF0F766E),
                  title: const Text('AI Noise Suppression', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Filter background chatter and fan noise', style: TextStyle(fontSize: 12)),
                  onChanged: (v) => setState(() => _noiseSuppression = v),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile.adaptive(
                  value: _echoCancellation,
                  activeTrackColor: const Color(0xFF0F766E),
                  title: const Text('Acoustic Echo Cancellation', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Prevents speaker audio echoing into mic', style: TextStyle(fontSize: 12)),
                  onChanged: (v) => setState(() => _echoCancellation = v),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile.adaptive(
                  value: _autoSpeaker,
                  activeTrackColor: const Color(0xFF0F766E),
                  title: const Text('Auto Speakerphone on Video', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Automatically routes audio to loudspeaker', style: TextStyle(fontSize: 12)),
                  onChanged: (v) => setState(() => _autoSpeaker = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section: Notifications & Alerts
          _buildSectionHeader('CALL NOTIFICATIONS'),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  value: _callVibration,
                  activeTrackColor: const Color(0xFF0F766E),
                  title: const Text('Vibration on Incoming Call', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Haptic feedback when a consultant calls', style: TextStyle(fontSize: 12)),
                  onChanged: (v) => setState(() => _callVibration = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section: Server & Diagnostics
          _buildSectionHeader('API & SERVER CONNECTION'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Hostinger Cloud API', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded, size: 20, color: Color(0xFF0F766E)),
                      onPressed: _checkServerStatus,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _apiStatus.contains('Online')
                        ? const Color(0xFF10B981).withValues(alpha: 0.1)
                        : const Color(0xFFF59E0B).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _apiStatus,
                    style: TextStyle(
                      color: _apiStatus.contains('Online') ? const Color(0xFF047857) : const Color(0xFFB45309),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Base URL: ${AppConstants.apiBaseUrl}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section: About & Sign Out
          _buildSectionHeader('APP INFO & LOGOUT'),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded, color: Color(0xFF0F766E)),
                  title: Text('Clarity Consultant Platform', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text('Version 1.0.0 (Build 2026.10)', style: TextStyle(fontSize: 12)),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.power_settings_new_rounded, color: Colors.redAccent),
                  title: const Text('Log Out', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.redAccent)),
                  subtitle: const Text('Disconnect session on this phone', style: TextStyle(fontSize: 12)),
                  onTap: _handleLogout,
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
