import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/api_service.dart';
import '../services/posts_service.dart';
import '../widgets/post_card.dart';
import '../widgets/ui.dart';
import 'compose_thread_screen.dart';
import 'post_comments_screen.dart';

/// Feed of threads posted by consultants. Everyone can like, comment and share;
/// consultants also get "My threads" and a button to post.
class ThreadsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  /// Opens the consultant's profile when their name is tapped.
  final void Function(PostAuthor author)? onOpenAuthor;

  const ThreadsScreen({super.key, this.onOpenDrawer, this.onOpenAuthor});

  @override
  State<ThreadsScreen> createState() => _ThreadsScreenState();
}

class _ThreadsScreenState extends State<ThreadsScreen> {
  final _service = PostsService();
  final _scroll = ScrollController();

  List<Post>? _posts;
  bool _failed = false;
  bool _hasMore = false;
  bool _loadingMore = false;
  bool _mineOnly = false;
  int _loadToken = 0;

  bool get _isConsultant => ApiService().currentUser?.role == 'consultant';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AppConstants.callHangup : null));
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    final page = await _service.feed(mine: _mineOnly);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _failed = page == null && _posts == null;
      if (page != null) {
        _posts = page.posts;
        _hasMore = page.hasMore;
      }
    });
    if (page == null && _posts != null) _toast('Could not refresh threads.', error: true);
  }

  void _onScroll() {
    if (_hasMore && !_loadingMore && _scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _loadMore() async {
    final posts = _posts;
    if (posts == null || posts.isEmpty) return;
    final token = _loadToken;
    setState(() => _loadingMore = true);
    final page = await _service.feed(beforeId: posts.last.id, mine: _mineOnly);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _loadingMore = false;
      if (page != null) {
        posts.addAll(page.posts);
        _hasMore = page.hasMore;
      }
    });
  }

  void _setMineOnly(bool mine) {
    if (mine == _mineOnly) return;
    setState(() {
      _mineOnly = mine;
      _posts = null;
      _failed = false;
      _hasMore = false;
      _loadingMore = false;
    });
    _load();
  }

  Future<void> _toggleLike(Post post) async {
    final liked = !post.likedByMe;
    setState(() {
      post.likedByMe = liked;
      post.likeCount += liked ? 1 : -1;
    });
    final count = await _service.setLiked(post.id, liked);
    if (!mounted) return;
    if (count == null) {
      setState(() {
        post.likedByMe = !liked;
        post.likeCount += liked ? -1 : 1;
      });
      _toast('Could not update your like.', error: true);
    } else if (post.likedByMe == liked) {
      setState(() => post.likeCount = count);
    }
  }

  Future<void> _openComments(Post post) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PostCommentsScreen(post: post)));
    if (mounted) setState(() {});
  }

  Future<void> _share(Post post) async {
    final text = [
      '${post.author.name} on Ank Talks:',
      if (post.body.isNotEmpty) post.body,
      if (post.hasImage) post.imageUrl!,
    ].join('\n\n');
    try {
      final result = await SharePlus.instance.share(ShareParams(text: text, subject: 'Thread by ${post.author.name}'));
      if (result.status == ShareResultStatus.dismissed) return;
    } catch (_) {
      _toast('Could not open sharing on this phone.', error: true);
      return;
    }
    if (mounted) setState(() => post.shareCount++);
    _service.recordShare(post.id);
  }

  Future<void> _delete(Post post) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this thread?'),
        content: const Text('It will be removed for everyone, along with its likes and comments.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final error = await _service.deletePost(post.id);
    if (!mounted) return;
    if (error != null) {
      _toast(error, error: true);
      return;
    }
    setState(() => _posts?.remove(post));
    _toast('Thread deleted');
  }

  Future<void> _compose() async {
    final created = await Navigator.of(context).push<Post>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ComposeThreadScreen()),
    );
    if (created == null || !mounted) return;
    setState(() => (_posts ??= []).insert(0, created));
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _toast('Thread posted');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        leading: widget.onOpenDrawer == null
            ? null
            : IconButton(icon: const Icon(Icons.menu_rounded), tooltip: 'Menu', onPressed: widget.onOpenDrawer),
        title: const Text('Threads'),
        bottom: _isConsultant
            ? PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('All threads')),
                        ButtonSegment(value: true, label: Text('My threads')),
                      ],
                      selected: {_mineOnly},
                      onSelectionChanged: (s) => _setMineOnly(s.first),
                    ),
                  ),
                ),
              )
            : null,
      ),
      floatingActionButton: _isConsultant
          ? FloatingActionButton.extended(
              onPressed: _compose,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('New thread'),
            )
          : null,
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    final posts = _posts;
    if (posts == null && !_failed) return const Center(child: CircularProgressIndicator());

    // Scrollable so pull-to-refresh works on empty and error states too.
    Widget message(Widget child) => LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(height: box.maxHeight, child: child),
          ),
        );

    if (posts == null) {
      return message(EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load threads',
        message: 'Check your connection and try again.',
        action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
      ));
    }
    if (posts.isEmpty) {
      return message(EmptyState(
        icon: Icons.forum_outlined,
        title: _mineOnly ? 'You haven\'t posted yet' : 'No threads yet',
        message: _isConsultant
            ? 'Share a tip or an update. Clients see your threads in their app and can like, comment and share them.'
            : 'When consultants post updates and tips, they will appear here.',
        action: _isConsultant ? FilledButton(onPressed: _compose, child: const Text('Post a thread')) : null,
      ));
    }

    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: 8, bottom: _isConsultant ? 96 : 24),
      itemCount: posts.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= posts.length) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final post = posts[i];
        return PostCard(
          key: ValueKey(post.id),
          post: post,
          onLike: () => _toggleLike(post),
          onComment: () => _openComments(post),
          onShare: () => _share(post),
          onDelete: post.isMine ? () => _delete(post) : null,
          onOpenAuthor: widget.onOpenAuthor == null || post.isMine ? null : () => widget.onOpenAuthor!(post.author),
        );
      },
    );
  }
}
