import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'home_screen.dart';
import 'users_screen.dart';
import 'call_history_screen.dart';
import 'wallet_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'chats_screen.dart';
import 'threads_screen.dart';
import 'thread_profile_screen.dart';
import 'notifications_screen.dart';
import 'consultant_detail_screen.dart';
import '../services/chat_service.dart';
import '../services/posts_service.dart';
import 'login_screen.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/firebase_signaling_service.dart';
import '../services/call_notification_service.dart';
import '../theme/app_theme.dart';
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

  double _walletBalance = 0;
  int _availableMinutes = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _startIncomingCallListener();
    _loadWalletStats();
    PostsService().refreshUnread();
    // A professional's thread profile links to their booking page (call, message, reviews).
    ThreadProfileScreen.openConsultantPage = (context, consultantId) => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ConsultantDetailScreen(consultantId: consultantId)),
        );
  }

  Future<void> _openNotifications() async {
    Navigator.pop(context); // close the drawer
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    PostsService().refreshUnread();
  }

  Future<void> _loadWalletStats() async {
    try {
      final data = await ApiService().getWalletDetails();
      if (data != null && mounted) {
        setState(() {
          _walletBalance = (data['wallet_balance_inr'] as num?)?.toDouble() ?? 0;
          _availableMinutes = (data['available_minutes'] as num?)?.toInt() ?? 0;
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
            callerName: session.peerName ?? 'Ank Talks Call',
            callerAvatar: session.peerAvatar,
            callerTitle: session.peerTitle,
            callType: session.callType,
          );

          // 2. In-app heads-up call banner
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

          CallNotificationService().showIncomingCallNotification(
            roomId: incoming.roomId,
            callerName: incoming.peerName ?? 'Ank Talks Call',
            callerAvatar: incoming.peerAvatar,
            callerTitle: incoming.peerTitle,
            callType: incoming.callType,
          );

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
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to book consultations.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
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
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }

  void _openDrawer() {
    _loadWalletStats();
    ChatService().conversations(); // refreshes the unread badge
    PostsService().refreshUnread();
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(ApiService().currentUser),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          HomeScreen(onOpenDrawer: _openDrawer),
          UsersScreen(onOpenDrawer: _openDrawer),
          CallHistoryScreen(onOpenDrawer: _openDrawer),
          WalletScreen(onOpenDrawer: _openDrawer),
          ProfileScreen(onOpenDrawer: _openDrawer),
          SettingsScreen(onOpenDrawer: _openDrawer),
          ChatsScreen(onOpenDrawer: _openDrawer),
          ThreadsScreen(onOpenDrawer: _openDrawer),
        ],
      ),
    );
  }

  Widget _buildDrawer(UserModel? user) {
    final textTheme = Theme.of(context).textTheme;
    final name = user?.name.trim().isNotEmpty == true ? user!.name.trim() : 'Guest';

    return Drawer(
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Profile header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppConstants.primarySoft,
                    backgroundImage: user?.avatar?.isNotEmpty == true ? CachedNetworkImageProvider(user!.avatar!) : null,
                    child: user?.avatar?.isNotEmpty == true
                        ? null
                        : Text(
                            name[0].toUpperCase(),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppConstants.primaryDark),
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleMedium),
                        if (user != null && user.contactLabel.isNotEmpty && user.contactLabel != name)
                          Text(
                            user.contactLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Wallet summary
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                color: AppConstants.background,
                borderRadius: AppRadius.mdAll,
                child: InkWell(
                  borderRadius: AppRadius.mdAll,
                  onTap: () => _select(3),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_outlined, color: AppConstants.primary, size: 20),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: Text('$_availableMinutes min available', style: textTheme.titleSmall)),
                        Text(
                          '${AppConstants.currencySymbol}${_walletBalance.toStringAsFixed(0)}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Divider(),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  _drawerItem(0, Icons.search_rounded, 'Find an expert'),
                  _drawerItem(7, Icons.forum_outlined, 'Threads'),
                  _drawerItem(
                    -1,
                    Icons.notifications_none_rounded,
                    'Notifications',
                    badge: PostsService().unreadNotifications,
                    onTap: _openNotifications,
                  ),
                  _drawerItem(6, Icons.chat_bubble_outline_rounded, 'Messages', badge: ChatService().unreadCount),
                  _drawerItem(1, Icons.people_outline_rounded, 'All consultants'),
                  _drawerItem(2, Icons.history_rounded, 'Call history'),
                  _drawerItem(3, Icons.account_balance_wallet_outlined, 'Wallet'),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
                  _drawerItem(4, Icons.person_outline_rounded, 'Profile'),
                  _drawerItem(5, Icons.settings_outlined, 'Settings'),
                ],
              ),
            ),

            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppConstants.callHangup),
              title: const Text('Sign out', style: TextStyle(color: AppConstants.callHangup, fontWeight: FontWeight.w600)),
              onTap: _confirmSignOut,
            ),
          ],
        ),
      ),
    );
  }

  void _select(int index) {
    Navigator.pop(context);
    setState(() => _currentIndex = index);
  }

  /// [onTap] replaces switching to tab [index] (used for screens that open on top).
  Widget _drawerItem(int index, IconData icon, String title, {ValueNotifier<int>? badge, VoidCallback? onTap}) {
    final selected = _currentIndex == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: ListTile(
        selected: selected,
        selectedTileColor: AppConstants.primarySoft,
        selectedColor: AppConstants.primaryDark,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        leading: Icon(icon, size: 22),
        title: Text(title, style: TextStyle(fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
        trailing: badge == null
            ? null
            : ValueListenableBuilder<int>(
                valueListenable: badge,
                builder: (_, count, _) => count <= 0
                    ? const SizedBox.shrink()
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: AppConstants.primary, borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
              ),
        onTap: onTap ?? () => _select(index),
      ),
    );
  }
}
