import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'consultant_dashboard_screen.dart';
import 'call_history_screen.dart';
import 'consultant_earnings_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'login_screen.dart';
import 'chats_screen.dart';
import '../services/chat_service.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/firebase_signaling_service.dart';
import '../services/call_notification_service.dart';
import '../widgets/whatsapp_call_notification_overlay.dart';

class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _currentIndex;
  Timer? _incomingCallTimer;
  bool _isCheckingCall = false;

  double _totalEarnings = 0.0;
  int _totalMinutes = 0;
  bool _isOnline = true;
  bool _isUpdatingStatus = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _isOnline = ApiService().currentUser?.isOnline ?? true;
    ChatService().conversations(); // load unread count for the menu badge
    _startIncomingCallListener();
    _loadLiveEarnings();
  }

  Future<void> _loadLiveEarnings() async {
    try {
      final profileData = await ApiService().getProfileWithStats();
      if (profileData != null && mounted) {
        setState(() {
          final stats = profileData['stats'];
          if (stats != null) {
            _totalEarnings = (stats['total_earned'] as num?)?.toDouble() ?? 1250.0;
            _totalMinutes = (stats['total_minutes'] as num?)?.toInt() ?? 25;
          }
          final user = ApiService().currentUser;
          if (user != null) {
            _isOnline = user.isOnline;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleOnlineStatus(bool value) async {
    setState(() {
      _isOnline = value;
      _isUpdatingStatus = true;
    });

    try {
      final success = await ApiService().updateOnlineStatus(value);
      if (!success && mounted) {
        setState(() => _isOnline = !value);
      }
    } catch (_) {
      if (mounted) setState(() => _isOnline = !value);
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  StreamSubscription? _firebaseCallSubscription;

  void _startIncomingCallListener() {
    // 1. Instant Real-time Firebase Firestore Stream Listener (sub-100ms)
    final currentUser = ApiService().currentUser;
    if (currentUser != null && currentUser.id > 0 && FirebaseSignalingService().isInitialized) {
      _firebaseCallSubscription?.cancel();
      _firebaseCallSubscription = FirebaseSignalingService().listenForIncomingCalls(
        myUserId: currentUser.id,
        onIncomingCall: (callData) async {
          if (!mounted) return;
          final session = CallSessionModel(
            id: 0,
            roomId: callData['room_id'] ?? '',
            callerId: callData['caller_id'] ?? 0,
            receiverId: currentUser.id,
            callType: callData['call_type'] ?? 'video',
            status: 'ringing',
            startTime: DateTime.now().toIso8601String(),
            peerName: callData['caller_name'],
            peerAvatar: callData['caller_avatar'],
            peerTitle: callData['caller_title'],
          );

          // 1. Android System-level Heads-Up Call Notification
          CallNotificationService().showIncomingCallNotification(
            roomId: session.roomId,
            callerName: session.peerName ?? 'Clarity Call',
            callerAvatar: session.peerAvatar,
            callerTitle: session.peerTitle,
            callType: session.callType,
          );

          // 2. WhatsApp in-app heads-up call banner
          WhatsAppCallNotificationOverlay().show(
            context: context,
            callSession: session,
          );
        },
      );
    }

    // 2. Secondary fallback polling
    _incomingCallTimer?.cancel();
    _incomingCallTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_isCheckingCall || !mounted) return;
      _isCheckingCall = true;

      try {
        final incoming = await ApiService().checkIncomingCall();
        if (incoming != null && mounted) {
          _incomingCallTimer?.cancel();

          // 1. Android System-level Heads-Up Call Notification
          CallNotificationService().showIncomingCallNotification(
            roomId: incoming.roomId,
            callerName: incoming.peerName ?? 'Clarity Call',
            callerAvatar: incoming.peerAvatar,
            callerTitle: incoming.peerTitle,
            callType: incoming.callType,
          );

          // 2. WhatsApp in-app heads-up call banner
          WhatsAppCallNotificationOverlay().show(
            context: context,
            callSession: incoming,
          );
          if (mounted) _startIncomingCallListener();
        }
      } catch (_) {
      } finally {
        _isCheckingCall = false;
      }
    });
  }

  @override
  void dispose() {
    WhatsAppCallNotificationOverlay().dismiss();
    _firebaseCallSubscription?.cancel();
    _incomingCallTimer?.cancel();
    super.dispose();
  }

  void _openDrawer() {
    ChatService().conversations(); // refreshes the unread badge
    _scaffoldKey.currentState?.openDrawer();
  }

  List<Widget> _getScreens() {
    return [
      ConsultantDashboardScreen(onOpenDrawer: _openDrawer),
      CallHistoryScreen(onOpenDrawer: _openDrawer),
      ConsultantEarningsScreen(onOpenDrawer: _openDrawer),
      ProfileScreen(onOpenDrawer: _openDrawer),
      SettingsScreen(onOpenDrawer: _openDrawer),
      ChatsScreen(onOpenDrawer: _openDrawer),
    ];
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Confirm Sign Out', style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text('Are you sure you want to end your consultant studio session?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
          transitionDuration: const Duration(milliseconds: 350),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = _getScreens();

    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildConsultantDrawer(),
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      // Bottom navigation removed entirely in favor of executive Sidebar Navigation Drawer
      bottomNavigationBar: null,
    );
  }

  Widget _buildConsultantDrawer() {
    final user = ApiService().currentUser;
    final name = user?.name ?? 'Advisor Specialist';
    final avatar = user?.avatar;
    final title = user?.title ?? 'Strategic Advisor';
    final hourlyRate = user?.hourlyRate ?? 1500.0;
    final category = (user?.category ?? 'TECH').toUpperCase();

    return Drawer(
      backgroundColor: const Color(0xFF0F172A), // Luxury Dark Slate Sidebar
      child: SafeArea(
        child: Column(
          children: [
            // 1. Advisor Header Card
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFF1E293B), width: 1.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Avatar with Live Status indicator ring
                      Stack(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _isOnline ? const Color(0xFF10B981) : Colors.white24,
                                width: 2.5,
                              ),
                            ),
                            child: ClipOval(
                              child: avatar != null && avatar.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: avatar,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, __, ___) => const Icon(Icons.person, color: Colors.white, size: 30),
                                    )
                                  : const Icon(Icons.person, color: Colors.white, size: 30),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: _isOnline ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF0F172A), width: 2.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669).withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                '★ $category • ₹${hourlyRate.toStringAsFixed(0)}/hr',
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Online Availability Toggle inside Drawer
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _isOnline ? const Color(0xFF10B981) : Colors.white38,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _isOnline ? 'Available for Calls' : 'Offline (Busy)',
                                  style: TextStyle(
                                    color: _isOnline ? Colors.white : Colors.white60,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _isUpdatingStatus
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                              )
                            : Switch.adaptive(
                                value: _isOnline,
                                activeTrackColor: const Color(0xFF10B981),
                                onChanged: _toggleOnlineStatus,
                              ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Live Earnings Summary Pill
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 2);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF065F46), Color(0xFF047857)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF059669).withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.currency_rupee_rounded, color: Colors.white, size: 18),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'EARNINGS • $_totalMinutes MINS',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.5,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '₹${_totalEarnings.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Payouts',
                                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                                SizedBox(width: 3),
                                Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 12),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Navigation Menu Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                children: [
                  _buildDrawerItem(
                    index: 0,
                    icon: Icons.dashboard_rounded,
                    title: 'Advisor Studio',
                    subtitle: 'Real-time consult controls',
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: ChatService().unreadCount,
                    builder: (_, unread, _) => _buildDrawerItem(
                      index: 5,
                      icon: Icons.chat_bubble_rounded,
                      title: 'Messages',
                      subtitle: 'Chat with your clients',
                      badge: unread > 0 ? '$unread new' : null,
                    ),
                  ),
                  _buildDrawerItem(
                    index: 1,
                    icon: Icons.phone_in_talk_rounded,
                    title: 'Consultation Logs',
                    subtitle: 'Client session history',
                  ),
                  _buildDrawerItem(
                    index: 2,
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'Earnings & Payouts',
                    subtitle: 'Bank transfer & UPI withdrawal',
                    badge: '₹${_totalEarnings.toStringAsFixed(0)}',
                  ),
                  _buildDrawerItem(
                    index: 3,
                    icon: Icons.person_rounded,
                    title: 'Profile & Hourly Rate',
                    subtitle: 'Bio, expertise & credentials',
                  ),
                  _buildDrawerItem(
                    index: 4,
                    icon: Icons.settings_rounded,
                    title: 'Audio / Video Engine',
                    subtitle: 'WebRTC HD streaming settings',
                  ),
                ],
              ),
            ),

            // 3. Live Server Indicator & Sign Out
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFF1E293B), width: 1.5)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Hostinger Cloud • Live v1.2.0',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF334155)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18),
                      label: const Text(
                        'Sign Out Advisor',
                        style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        _handleLogout();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required int index,
    required IconData icon,
    required String title,
    required String subtitle,
    String? badge,
  }) {
    final isSelected = _currentIndex == index;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.pop(context); // Close drawer
            if (_currentIndex != index) {
              setState(() => _currentIndex = index);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF059669).withValues(alpha: 0.18) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isSelected ? Border.all(color: const Color(0xFF059669).withValues(alpha: 0.4)) : null,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isSelected ? const Color(0xFF34D399) : const Color(0xFF94A3B8),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFFE2E8F0),
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
