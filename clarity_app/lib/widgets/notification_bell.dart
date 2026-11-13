import 'package:flutter/material.dart';
import '../constants.dart';
import '../screens/notifications_screen.dart';
import '../services/posts_service.dart';

/// Header button that opens Notifications, with a badge for unread ones.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  Future<void> _open(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    PostsService().refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: PostsService().unreadNotifications,
      builder: (context, count, _) => IconButton(
        tooltip: count > 0 ? 'Notifications ($count new)' : 'Notifications',
        onPressed: () => _open(context),
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text(count > 99 ? '99+' : '$count'),
          backgroundColor: AppConstants.callHangup,
          child: const Icon(Icons.notifications_none_rounded),
        ),
      ),
    );
  }
}
