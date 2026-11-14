import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/api_service.dart';
import '../services/posts_service.dart';
import '../widgets/notification_bell.dart';
import '../widgets/thread_list.dart';
import '../widgets/ui.dart';
import 'compose_thread_screen.dart';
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
  ThreadSort _sort = ThreadSort.latest;
  ThreadPeriod _period = ThreadPeriod.all;
  GlobalKey<ThreadListState> _listKey = GlobalKey<ThreadListState>();

  bool get _isConsultant => ApiService().currentUser?.role == 'consultant';
  bool get _isFiltered => _sort != ThreadSort.latest || _period != ThreadPeriod.all;

  static String _sortLabel(ThreadSort s) => s == ThreadSort.top ? 'Most reach' : 'Newest';

  static String _periodLabel(ThreadPeriod p) => switch (p) {
        ThreadPeriod.day => 'Today',
        ThreadPeriod.week => 'This week',
        ThreadPeriod.month => 'This month',
        ThreadPeriod.all => 'Any time',
      };

  void _applyFilters(ThreadSort sort, ThreadPeriod period) {
    if (sort == _sort && period == _period) return;
    setState(() {
      _sort = sort;
      _period = period;
      _listKey = GlobalKey<ThreadListState>(); // reload with the new order
    });
  }

  Future<void> _openFilters() async {
    var sort = _sort;
    var period = _period;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final textTheme = Theme.of(ctx).textTheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Sort by', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final s in ThreadSort.values)
                        ChoiceChip(
                          label: Text(_sortLabel(s)),
                          selected: sort == s,
                          onSelected: (_) => setSheet(() => sort = s),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Most reach puts threads with the most likes, comments and shares first.',
                    style: textTheme.bodySmall?.copyWith(color: AppConstants.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  Text('Posted', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in ThreadPeriod.values)
                        ChoiceChip(
                          label: Text(_periodLabel(p)),
                          selected: period == p,
                          onSelected: (_) => setSheet(() => period = p),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setSheet(() {
                            sort = ThreadSort.latest;
                            period = ThreadPeriod.all;
                          }),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Show threads')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (apply == true && mounted) _applyFilters(sort, period);
  }

  /// Shown above the threads while a sort or time filter is on.
  Widget? _filterBar() {
    if (!_isFiltered) return null;
    final parts = [
      if (_sort != ThreadSort.latest) _sortLabel(_sort),
      if (_period != ThreadPeriod.all) _periodLabel(_period),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          const Icon(Icons.tune_rounded, size: 18, color: AppConstants.primary),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: _openFilters,
              child: Text(
                parts.join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppConstants.primaryDark),
              ),
            ),
          ),
          TextButton(
            onPressed: () => _applyFilters(ThreadSort.latest, ThreadPeriod.all),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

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

  Widget _empty() {
    if (_period != ThreadPeriod.all) {
      return EmptyState(
        icon: Icons.filter_alt_off_outlined,
        title: 'No threads from ${_periodLabel(_period).toLowerCase()}',
        message: 'Try a longer time range.',
        action: OutlinedButton(
          onPressed: () => _applyFilters(_sort, ThreadPeriod.all),
          child: const Text('Show any time'),
        ),
      );
    }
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
          IconButton(
            tooltip: 'Sort & filter',
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: _isFiltered,
              smallSize: 8,
              backgroundColor: AppConstants.primary,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          const NotificationBell(),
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
        header: _filterBar(),
        loader: (beforeId, offset) => _service.feed(
          beforeId: beforeId,
          offset: offset,
          mine: tab == _Tab.mine,
          following: tab == _Tab.following,
          sort: _sort,
          period: _period,
        ),
        empty: _empty(),
        bottomPadding: _isConsultant ? 96 : 24,
      ),
    );
  }
}
