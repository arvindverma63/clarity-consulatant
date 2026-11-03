import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final List<Map<String, dynamic>> _notifications = [
    {
      'title': 'Welcome to ConnectCare',
      'message': 'Your ConnectCare journey starts here.',
      'time': 'Just now',
      'type': 'welcome',
      'isRead': false,
    },
    {
      'title': 'Support Available',
      'message': 'Our support team is available to assist you.',
      'time': 'Today',
      'type': 'support',
      'isRead': false,
    },
    {
      'title': 'Privacy Reminder',
      'message': 'Remember to keep your account information private.',
      'time': 'Yesterday',
      'type': 'privacy',
      'isRead': true,
    },
    {
      'title': 'New Features',
      'message': 'Explore messages, calls and shared files.',
      'time': '2 days ago',
      'type': 'updates',
      'isRead': true,
    },
  ];

  IconData _getIcon(String type) {
    switch (type) {
      case 'welcome':
        return Icons.waving_hand_outlined;
      case 'support':
        return Icons.support_agent;
      case 'privacy':
        return Icons.security_outlined;
      default:
        return Icons.campaign_outlined;
    }
  }

  void _markAllAsRead() {
    setState(() {
      for (final notification in _notifications) {
        notification['isRead'] = true;
      }
    });
  }

  void _clearAll() {
    setState(() {
      _notifications.clear();
    });
  }

  void _markAsRead(int index) {
    setState(() {
      _notifications[index]['isRead'] = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications
        .where((notification) => !notification['isRead'])
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_notifications.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'read') {
                  _markAllAsRead();
                } else if (value == 'clear') {
                  _clearAll();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'read', child: Text('Mark all as read')),
                PopupMenuItem(value: 'clear', child: Text('Clear all')),
              ],
            ),
        ],
      ),
      body: _notifications.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 55,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No notifications',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'You are all caught up!',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'You have $unreadCount unread notifications',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ...List.generate(_notifications.length, (index) {
                  final notification = _notifications[index];
                  final isRead = notification['isRead'] as bool;

                  return Card(
                    color: isRead
                        ? Colors.white
                        : AppTheme.primaryColor.withValues(alpha: 0.08),
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primaryColor.withValues(
                          alpha: 0.12,
                        ),
                        child: Icon(
                          _getIcon(notification['type'] as String),
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      title: Text(
                        notification['title'] as String,
                        style: TextStyle(
                          fontWeight: isRead
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(notification['message'] as String),
                            const SizedBox(height: 6),
                            Text(
                              notification['time'] as String,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      trailing: isRead
                          ? const Icon(
                              Icons.check_circle_outline,
                              color: Colors.grey,
                            )
                          : const Icon(
                              Icons.circle,
                              color: AppTheme.primaryColor,
                              size: 12,
                            ),
                      onTap: () => _markAsRead(index),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                const Text(
                  'Demo mode: Notifications are sample data and '
                  'will reset when this screen is recreated.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
    );
  }
}
