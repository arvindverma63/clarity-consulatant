import 'dart:async';
import 'package:flutter/material.dart';
import 'consultant_dashboard_screen.dart';
import 'call_history_screen.dart';
import 'wallet_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/firebase_signaling_service.dart';
import '../widgets/whatsapp_call_notification_overlay.dart';

class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;
  Timer? _incomingCallTimer;
  bool _isCheckingCall = false;

  final List<Widget> _screens = const [
    ConsultantDashboardScreen(),
    CallHistoryScreen(),
    WalletScreen(),
    ProfileScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _startIncomingCallListener();
  }

  StreamSubscription? _firebaseCallSubscription;

  void _startIncomingCallListener() {
    // 1. Instant Real-time Firebase Firestore Stream Listener (sub-100ms)
    final currentUser = ApiService().currentUser;
    if (currentUser != null && FirebaseSignalingService().isInitialized) {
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

          // Trigger WhatsApp-style Incoming Call Notification with Accept/Reject & WhatsApp Ringtone
          WhatsAppCallNotificationOverlay().show(
            context: context,
            callSession: session,
          );
        },
      );
    }

    // 2. Continuous Secondary / Fallback Polling every 3 seconds
    _incomingCallTimer?.cancel();
    _incomingCallTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_isCheckingCall || !mounted) return;
      _isCheckingCall = true;

      try {
        final incoming = await ApiService().checkIncomingCall();
        if (incoming != null && mounted) {
          _incomingCallTimer?.cancel();
          // Trigger WhatsApp-style Incoming Call Notification with Accept/Reject & WhatsApp Ringtone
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.dashboard_rounded, Icons.dashboard_outlined, 'Dashboard'),
                _buildNavItem(1, Icons.phone_in_talk_rounded, Icons.phone_in_talk_outlined, 'Calls'),
                _buildNavItem(2, Icons.account_balance_wallet_rounded, Icons.account_balance_wallet_outlined, 'Earnings'),
                _buildNavItem(3, Icons.person_rounded, Icons.person_outline_rounded, 'Profile'),
                _buildNavItem(4, Icons.settings_rounded, Icons.settings_outlined, 'Settings'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData activeIcon, IconData inactiveIcon, String label) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () {
        if (_currentIndex != index) {
          setState(() => _currentIndex = index);
        }
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 14 : 10,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF059669).withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : inactiveIcon,
              size: 22,
              color: isSelected ? const Color(0xFF059669) : const Color(0xFF94A3B8),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF059669),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
