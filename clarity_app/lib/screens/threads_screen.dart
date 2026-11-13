import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/api_service.dart';
import '../services/posts_service.dart';
import '../widgets/thread_list.dart';
import '../widgets/ui.dart';
import 'compose_thread_screen.dart';
import 'notifications_screen.dart';
import 'thread_search_screen.dart';

enum _Tab { all, following, mine }

/// Feed of threads posted by consultants. Everyone can like, comment, share and follow;
/// consultants also get "My threads" and a button to post.
class ThreadsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ThreadsScreen({super.key, this.onOpenDrawer});

  @override
  State<ThreadsScreen> createState() => _ThreadsScreenState();
}

class _ThreadsScreenState extends State<ThreadsScreen> {
  final _service = PostsService();
  _Tab _tab = _Tab.all;
  GlobalKey<ThreadListState> _listKey = GlobalKey<ThreadListState>();

  bool get _isConsultant => ApiService().currentUser?.role == 'consultant';

  @override
  void initState() {
    super.initState();
    _service.refreshUnread();
  }

  void _setTab(_Tab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _listKey = GlobalKey<ThreadListState>(); // fresh list for the new tab
    });
  }

  Future<void> _compose() async {
    final created = await Navigator.of(context).push<Post>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ComposeThreadScreen()),
    );
    if (created == null || !mounted) return;
    if (_tab == _Tab.following) {
      _setTab(_Tab.mine);
    } else {
      _listKey.currentState?.insertTop(created);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Thread posted')));
  }

  void _openSearch() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThreadSearchScreen()));
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    _service.refreshUnread();
  }

  Widget _empty() {
    switch (_tab) {
      case _Tab.following:
        return const EmptyState(
          icon: Icons.group_outlined,
          title: 'Nothing from people you follow yet',
          message: 'Tap Follow on a thread or a professional\'s profile to see their threads here.',
        );
      case _Tab.mine:
        return EmptyState(
          icon: Icons.forum_outlined,
          title: 'You haven\'t posted yet',
          message: 'Share a tip or an update. Clients see your threads in their app and can like, comment and share them.',
          action: FilledButton(onPressed: _compose, child: const Text('Post a thread')),
        );
      case _Tab.all:
        return EmptyState(
          icon: Icons.forum_outlined,
          title: 'No threads yet',
          message: _isConsultant
              ? 'Be the first to share a tip or an update with clients.'
              : 'When consultants post updates and tips, they will appear here.',
          action: _isConsultant ? FilledButton(onPressed: _compose, child: const Text('Post a thread')) : null,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tab = _tab;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        leading: widget.onOpenDrawer == null
            ? null
            : IconButton(icon: const Icon(Icons.menu_rounded), tooltip: 'Menu', onPressed: widget.onOpenDrawer),
        title: const Text('Threads'),
        actions: [
          IconButton(icon: const Icon(Icons.search_rounded), tooltip: 'Search threads', onPressed: _openSearch),
          ValueListenableBuilder<int>(
            valueListenable: _service.unreadNotifications,
            builder: (_, count, _) => IconButton(
              tooltip: count > 0 ? 'Notifications ($count new)' : 'Notifications',
              onPressed: _openNotifications,
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text(count > 99 ? '99+' : '$count'),
                backgroundColor: AppConstants.callHangup,
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_Tab>(
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(value: _Tab.all, label: Text('All')),
                  const ButtonSegment(value: _Tab.following, label: Text('Following')),
                  if (_isConsultant) const ButtonSegment(value: _Tab.mine, label: Text('Mine')),
                ],
                selected: {tab},
                onSelectionChanged: (s) => _setTab(s.first),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: _isConsultant
          ? FloatingActionButton.extended(
              onPressed: _compose,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('New thread'),
            )
          : null,
      body: ThreadList(
        key: _listKey,
        loader: (beforeId) => _service.feed(
          beforeId: beforeId,
          mine: tab == _Tab.mine,
          following: tab == _Tab.following,
        ),
        empty: _empty(),
        bottomPadding: _isConsultant ? 96 : 24,
      ),
    );
  }
}
