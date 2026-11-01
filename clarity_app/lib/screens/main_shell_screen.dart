import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'home_screen.dart';
import 'users_screen.dart';
import 'call_history_screen.dart';
import 'wallet_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'login_screen.dart';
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

  double _walletBalance = 500.0;
  int _availableMinutes = 30;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _startIncomingCallListener();
    _loadWalletStats();
  }

  Future<void> _loadWalletStats() async {
    try {
      final data = await ApiService().getWalletDetails();
      if (data != null && mounted) {
        setState(() {
          _walletBalance = (data['wallet_balance_inr'] as num?)?.toDouble() ?? 500.0;
          _availableMinutes = (data['available_minutes'] as num?)?.toInt() ?? 30;
        });
      }
    } catch (_) {}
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

          // 1. Android System-level Heads-Up Call Notification with sound & actions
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

  void _confirmSignOut() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to end your current session?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ApiService().logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  PageRouteBuilder(
                    pageBuilder: (context, a, b) => const LoginScreen(),
                    transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
                  ),
                  (route) => false,
                );
              }
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;

    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildProfessionalClientSidebar(user),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          HomeScreen(onOpenDrawer: () {
            _loadWalletStats();
            _scaffoldKey.currentState?.openDrawer();
          }),
          UsersScreen(onOpenDrawer: () {
            _loadWalletStats();
            _scaffoldKey.currentState?.openDrawer();
          }),
          CallHistoryScreen(onOpenDrawer: () {
            _loadWalletStats();
            _scaffoldKey.currentState?.openDrawer();
          }),
          WalletScreen(onOpenDrawer: () {
            _loadWalletStats();
            _scaffoldKey.currentState?.openDrawer();
          }),
          ProfileScreen(onOpenDrawer: () {
            _loadWalletStats();
            _scaffoldKey.currentState?.openDrawer();
          }),
          SettingsScreen(onOpenDrawer: () {
            _loadWalletStats();
            _scaffoldKey.currentState?.openDrawer();
          }),
        ],
      ),
    );
  }

  Widget _buildProfessionalClientSidebar(dynamic user) {
    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Luxury User Profile Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF10B981), width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 26,
                          backgroundColor: const Color(0xFF334155),
                          backgroundImage: user?.avatar != null ? CachedNetworkImageProvider(user!.avatar!) : null,
                          child: user?.avatar == null
                              ? Text(
                                  user?.name?.isNotEmpty == true ? user.name[0] : 'C',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Colors.white),
                                )
                              : null,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.shield_rounded, size: 12, color: Color(0xFF10B981)),
                            SizedBox(width: 4),
                            Text('Client', style: TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Text(
                    user?.name ?? 'Client Account',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    user?.email ?? 'client@clarity.com',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  const SizedBox(height: 14),

                  // Wallet Minutes & Rupee Preview Chip
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _currentIndex = 3);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.flash_on_rounded, size: 16, color: Color(0xFF38BDF8)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '$_availableMinutes Mins Available',
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '₹${_walletBalance.toStringAsFixed(0)}',
                            style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 13, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Sidebar Menu Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                children: [
                  _buildSectionLabel('CONSULTATION & DIRECTORY'),
                  _buildDrawerItem(
                    index: 0,
                    icon: Icons.search_rounded,
                    title: 'Browse Advisors',
                    subtitle: 'Find experts, dynamic filters',
                  ),
                  _buildDrawerItem(
                    index: 1,
                    icon: Icons.people_alt_rounded,
                    title: 'Advisors Directory',
                    subtitle: 'Explore certified consultants',
                  ),
                  _buildDrawerItem(
                    index: 2,
                    icon: Icons.history_rounded,
                    title: 'Call History',
                    subtitle: 'Logs & minutes spent',
                  ),

                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  _buildSectionLabel('WALLET & RECHARGE'),
                  _buildDrawerItem(
                    index: 3,
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'Recharge Minutes (₹)',
                    subtitle: 'Buy talk & video time',
                    badge: '$_availableMinutes Mins',
                  ),

                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  _buildSectionLabel('ACCOUNT & SUPPORT'),
                  _buildDrawerItem(
                    index: 4,
                    icon: Icons.person_outline_rounded,
                    title: 'My Profile',
                    subtitle: 'Personal details & avatar',
                  ),
                  _buildDrawerItem(
                    index: 5,
                    icon: Icons.tune_rounded,
                    title: 'Settings',
                    subtitle: 'Server & audio preferences',
                  ),
                ],
              ),
            ),

            // Drawer Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Live Hostinger Cloud Connected',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Clarity Client v1.2.0',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFEF4444),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                        onPressed: _confirmSignOut,
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 6, top: 4),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: Color(0xFF94A3B8),
          letterSpacing: 1.0,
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
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: isSelected ? const Color(0xFF0F766E).withValues(alpha: 0.1) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: isSelected
              ? const BorderSide(color: Color(0x4D0F766E), width: 1)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Icon(
            icon,
            color: isSelected ? const Color(0xFF0F766E) : const Color(0xFF64748B),
            size: 22,
          ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 14,
            color: isSelected ? const Color(0xFF0F766E) : const Color(0xFF0F172A),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 11,
            color: isSelected ? const Color(0xFF0F766E).withValues(alpha: 0.8) : const Color(0xFF94A3B8),
          ),
        ),
        trailing: badge != null
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F766E),
                  ),
                ),
              )
            : null,
        onTap: () {
          Navigator.pop(context);
          setState(() => _currentIndex = index);
        },
      ),
    ),
  );
  }
}
