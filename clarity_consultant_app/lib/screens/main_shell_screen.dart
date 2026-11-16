import 'dart:async';
import 'package:flutter/material.dart';
import 'consultant_dashboard_screen.dart';
import 'call_history_screen.dart';
import 'consultant_earnings_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'login_screen.dart';
import 'chats_screen.dart';
import 'threads_screen.dart';
import 'clients_screen.dart';
import 'notifications_screen.dart';
import 'status_screen.dart';
import '../services/posts_service.dart';
import '../services/status_service.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import '../services/presence_service.dart';
import '../services/firebase_signaling_service.dart';
import '../services/call_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import '../widgets/whatsapp_call_notification_overlay.dart';

/// Screen indexes used by the drawer.
class ShellTab {
  static const studio = 0;
  static const history = 1;
  static const earnings = 2;
  static const profile = 3;
  static const settings = 4;
  static const messages = 5;
  static const threads = 6;
  static const clients = 7;
  static const status = 8;
}

class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  const MainShellScreen({super.key, this.initialIndex = 0});

  /// Lets child screens switch tabs (e.g. dashboard -> earnings).
  static void selectTab(BuildContext context, int index) =>
      context.findAncestorStateOfType<_MainShellScreenState>()?._setTab(index);

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _currentIndex;
  Timer? _incomingCallTimer;
  bool _isCheckingCall = false;
  StreamSubscription? _firebaseCallSubscription;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    PresenceService().syncFromUser();
    ChatService().conversations(); // load unread count for the menu badge
    PostsService().refreshUnread();
    StatusService().loadStatuses();
    _startIncomingCallListener();
  }

  Future<void> _openNotifications() async {
    Navigator.pop(context); // close the drawer
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    PostsService().refreshUnread();
  }

  void _startIncomingCallListener() {
    // 1. Real-time Firestore listener
    final currentUser = ApiService().currentUser;
    if (currentUser != null && currentUser.id > 0 && FirebaseSignalingService().isInitialized) {
      _firebaseCallSubscription?.cancel();
      _firebaseCallSubscription = FirebaseSignalingService().listenForIncomingCalls(
        myUserId: currentUser.id,
        onIncomingCall: (callData) async {
          if (!mounted || CallNotificationService().isInCall) return;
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
          CallNotificationService().showIncomingCallNotification(
            roomId: session.roomId,
            callerName: session.peerName ?? 'Ank Talks Call',
            callerAvatar: session.peerAvatar,
            callerTitle: session.peerTitle,
            callType: session.callType,
          );
          WhatsAppCallNotificationOverlay().show(context: context, callSession: session);
        },
      );
    }

    // 2. Fallback polling
    _incomingCallTimer?.cancel();
    _incomingCallTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_isCheckingCall || !mounted || CallNotificationService().isInCall) return;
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
          WhatsAppCallNotificationOverlay().show(context: context, callSession: incoming);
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
    PostsService().refreshUnread();
    StatusService().loadStatuses();
    _scaffoldKey.currentState?.openDrawer();
  }

  void _setTab(int index) {
    if (mounted) setState(() => _currentIndex = index);
  }

  void _select(int index) {
    Navigator.pop(context);
    _setTab(index);
  }

  Future<void> _confirmSignOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will stop receiving client calls on this phone until you sign in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PresenceService().setOnline(false);
    await ApiService().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (context, a, b) => const LoginScreen(),
        transitionsBuilder: (context, a, _, c) => FadeTransition(opacity: a, child: c),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(ApiService().currentUser),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          ConsultantDashboardScreen(onOpenDrawer: _openDrawer),
          CallHistoryScreen(onOpenDrawer: _openDrawer),
          ConsultantEarningsScreen(onOpenDrawer: _openDrawer),
          ProfileScreen(onOpenDrawer: _openDrawer),
          SettingsScreen(onOpenDrawer: _openDrawer),
          ChatsScreen(onOpenDrawer: _openDrawer),
          ThreadsScreen(onOpenDrawer: _openDrawer),
          ClientsScreen(onOpenDrawer: _openDrawer),
          StatusScreen(onOpenDrawer: _openDrawer),
        ],
      ),
    );
  }

  Widget _buildDrawer(UserModel? user) {
    final textTheme = Theme.of(context).textTheme;
    final name = user?.name.trim().isNotEmpty == true ? user!.name.trim() : 'Consultant';

    return Drawer(
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: PresenceService().isOnline,
                    builder: (_, online, _) => AppAvatar(name: name, url: user?.avatar, size: 48, online: online),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleMedium),
                        Text(
                          user?.title?.isNotEmpty == true ? user!.title! : 'Consultant',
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

            // Availability
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ValueListenableBuilder<bool>(
                valueListenable: PresenceService().isOnline,
                builder: (_, online, _) => Material(
                  color: online ? AppConstants.primarySoft : AppConstants.background,
                  borderRadius: AppRadius.mdAll,
                  child: SwitchListTile(
                    value: online,
                    onChanged: (v) => PresenceService().setOnline(v),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                    title: Text(online ? 'Available for calls' : 'Away', style: textTheme.titleSmall),
                    subtitle: Text(
                      online ? 'Clients can call you now' : 'Clients can\'t call you',
                      style: textTheme.bodySmall,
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
                  _item(ShellTab.studio, Icons.space_dashboard_outlined, 'Studio'),
                  _item(ShellTab.status, Icons.donut_large_rounded, 'Status', badge: StatusService().unseenCount),
                  _item(ShellTab.threads, Icons.forum_outlined, 'Threads'),
                  _item(
                    -1,
                    Icons.notifications_none_rounded,
                    'Notifications',
                    badge: PostsService().unreadNotifications,
                    onTap: _openNotifications,
                  ),
                  _item(ShellTab.messages, Icons.chat_bubble_outline_rounded, 'Messages', badge: ChatService().unreadCount),
                  _item(ShellTab.clients, Icons.people_outline_rounded, 'Clients'),
                  _item(ShellTab.history, Icons.history_rounded, 'Call history'),
                  _item(ShellTab.earnings, Icons.account_balance_wallet_outlined, 'Earnings & payouts'),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
                  _item(ShellTab.profile, Icons.person_outline_rounded, 'Profile'),
                  _item(ShellTab.settings, Icons.settings_outlined, 'Settings'),
                ],
              ),
            ),

            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppConstants.callHangup),
              title: const Text('Sign out', style: TextStyle(color: AppConstants.callHangup, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(context);
                _confirmSignOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  /// [onTap] replaces switching to tab [index] (used for screens that open on top).
  Widget _item(int index, IconData icon, String title, {ValueNotifier<int>? badge, VoidCallback? onTap}) {
    final selected = _currentIndex == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: ListTile(
        selected: selected,
        selectedTileColor: AppConstants.primarySoft,
        selectedColor: AppConstants.primaryLight,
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
