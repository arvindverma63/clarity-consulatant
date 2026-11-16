import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:intl/intl.dart';
import '../constants.dart';
import '../models/chat_models.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import 'chat_avatar.dart';
import 'chat_screen.dart';

/// Conversation list ("Messages").
class ChatsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ChatsScreen({super.key, this.onOpenDrawer});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _chat = ChatService();
  List<ChatConversation>? _items;
  bool _failed = false;
  StreamSubscription<int>? _sub;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = _chat.incoming.listen((_) => _load());
    // Light background refresh so the list stays current without push.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await _chat.conversations();
    if (!mounted) return;
    setState(() {
      _failed = list == null && _items == null;
      if (list != null) _items = list;
    });
  }

  Future<void> _open(ChatConversation c) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatScreen(conversationId: c.id, peer: c.peer)),
    );
    _load();
  }

  String _time(DateTime? t) {
    if (t == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    if (day == today) return DateFormat.jm().format(t);
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    if (now.difference(t).inDays < 7) return DateFormat.E().format(t);
    return DateFormat('d/M/yy').format(t);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        leading: widget.onOpenDrawer == null
            ? null
            : IconButton(icon: const Icon(Icons.menu_rounded), tooltip: 'Menu', onPressed: widget.onOpenDrawer),
        title: const Text('Messages'),
        actions: const [NotificationBell()],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    if (_items == null && !_failed) return const Center(child: CircularProgressIndicator());

    Widget empty(IconData icon, String title, String msg, {Widget? action}) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Icon(icon, size: 48, color: AppConstants.textMuted),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: AppConstants.textSecondary)),
            ),
            if (action != null) ...[const SizedBox(height: 16), Center(child: action)],
          ],
        );

    if (_failed) {
      return empty(Icons.cloud_off_rounded, 'Could not load messages', 'Check your connection and try again.',
          action: OutlinedButton(onPressed: _load, child: const Text('Retry')));
    }
    if (_items!.isEmpty) {
      final isConsultant = ApiService().currentUser?.role == 'consultant';
      return empty(
        Icons.chat_bubble_outline_rounded,
        'No messages yet',
        isConsultant
            ? 'When a client messages you, the conversation will appear here.'
            : 'Open a consultant\'s profile and tap Message to start a conversation.',
      );
    }

    final myId = ApiService().currentUser?.id;
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _items!.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 84),
      itemBuilder: (context, i) {
        final c = _items![i];
        final unread = c.unread > 0;
        final isPending = c.isPending;
        final isRecipientRequest = isPending && !c.isRequester;
        final String preview;
        if (c.isDeclined) {
          preview = 'Chat request declined';
        } else if (isPending && c.isRequester) {
          preview = 'Request pending · Waiting for acceptance';
        } else if (c.lastMessage == null) {
          preview = 'No messages yet';
        } else if (c.lastSenderId == myId) {
          preview = 'You: ${c.lastMessage}';
        } else {
          preview = c.lastMessage!;
        }
        return Material(
          color: AppConstants.surface,
          child: InkWell(
            onTap: () => _open(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  ChatAvatar(name: c.peer.name, url: c.peer.avatar, size: 52, online: c.peer.isOnline),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      c.peer.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 16, fontWeight: unread ? FontWeight.w700 : FontWeight.w600),
                                    ),
                                  ),
                                  if (isRecipientRequest) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.shade100,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: Colors.amber.shade400, width: 0.5),
                                      ),
                                      child: Text(
                                        'Request',
                                        style: TextStyle(
                                          color: Colors.amber.shade900,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Text(
                              _time(c.lastMessageAt),
                              style: TextStyle(
                                fontSize: 12,
                                color: unread ? AppConstants.primary : AppConstants.textMuted,
                                fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: unread ? AppConstants.textPrimary : AppConstants.textSecondary,
                                  fontWeight: unread ? FontWeight.w500 : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (unread) ...[
                              const SizedBox(width: 8),
                              Container(
                                constraints: const BoxConstraints(minWidth: 22),
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppConstants.primary,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  c.unread > 99 ? '99+' : '${c.unread}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
