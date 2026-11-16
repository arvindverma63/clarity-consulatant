import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/posts_service.dart';
import '../widgets/thread_list.dart';
import '../widgets/ui.dart';
import 'thread_profile_screen.dart';

/// Thread activity: who liked, commented, replied or followed, and new threads from
/// professionals the user follows. Opening the screen marks everything as read.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _service = PostsService();
  final _scroll = ScrollController();

  List<ThreadNotification>? _items;
  bool _failed = false;
  bool _hasMore = false;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_hasMore && !_loadingMore && _scroll.position.extentAfter < 400) _loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final page = await _service.notifications();
    if (!mounted) return;
    setState(() {
      if (page == null) {
        _failed = _items == null;
        return;
      }
      _items = page.items;
      _hasMore = page.hasMore;
    });
    // The list keeps showing which rows were new; only the badge is cleared.
    if (page != null) _service.markNotificationsRead();
  }

  Future<void> _loadMore() async {
    final items = _items;
    if (items == null || items.isEmpty) return;
    setState(() => _loadingMore = true);
    final page = await _service.notifications(beforeId: items.last.id);
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      if (page != null) {
        items.addAll(page.items);
        _hasMore = page.hasMore;
      }
    });
  }

  void _open(ThreadNotification n) {
    final Widget? screen;
    if (n.type == 'follow') {
      screen = n.actorRole == 'consultant' ? ThreadProfileScreen(userId: n.actorId) : null;
    } else {
      screen = n.postId == null ? null : ThreadDetailScreen(postId: n.postId!);
    }
    if (screen != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen!));
  }

  static IconData _icon(String type) => switch (type) {
        'like' || 'comment_like' => Icons.favorite_rounded,
        'comment' => Icons.mode_comment_rounded,
        'reply' => Icons.reply_rounded,
        'follow' => Icons.person_add_alt_1_rounded,
        _ => Icons.forum_rounded,
      };

  static Color _color(String type) => switch (type) {
        'like' || 'comment_like' => AppConstants.callHangup,
        'follow' => AppConstants.secondary,
        _ => AppConstants.primary,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Notifications')),
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    final items = _items;
    if (items == null && !_failed) return const Center(child: CircularProgressIndicator());

    Widget message(Widget child) => LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(height: box.maxHeight, child: child),
          ),
        );

    if (items == null) {
      return message(EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load notifications',
        message: 'Check your connection and try again.',
        action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
      ));
    }
    if (items.isEmpty) {
      return message(const EmptyState(
        icon: Icons.notifications_none_rounded,
        title: 'No notifications yet',
        message: 'Likes, comments, replies and new followers will show up here.',
      ));
    }

    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: items.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= items.length) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        return _tile(items[i]);
      },
    );
  }

  Widget _tile(ThreadNotification n) {
    final name = n.actorName.trim().isEmpty ? 'Someone' : n.actorName.trim();
    return Material(
      key: ValueKey(n.id),
      color: n.read ? AppConstants.background : AppConstants.primarySoft.withValues(alpha: 0.35),
      child: InkWell(
        onTap: () => _open(n),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AppAvatar(name: name, url: n.actorAvatar, size: 44),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: _color(n.type),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppConstants.surface, width: 2),
                      ),
                      child: Icon(_icon(n.type), size: 11, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(fontSize: 15, height: 1.35, color: AppConstants.textPrimary),
                        children: [
                          TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: ' ${n.text}'),
                        ],
                      ),
                    ),
                    if (n.preview != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          n.preview!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, color: AppConstants.textSecondary),
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      postTimeLabel(n.createdAt),
                      style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A single thread, opened from a notification.
class ThreadDetailScreen extends StatelessWidget {
  final int postId;
  const ThreadDetailScreen({super.key, required this.postId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: const Text('Thread')),
      body: ThreadList(
        loader: (_, _) => PostsService().single(postId),
        empty: const EmptyState(
          icon: Icons.forum_outlined,
          title: 'This thread is no longer available',
          message: 'It may have been deleted.',
        ),
      ),
    );
  }
}
