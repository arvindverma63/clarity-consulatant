import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../screens/post_comments_screen.dart';
import '../screens/thread_profile_screen.dart';
import '../screens/thread_users_screen.dart';
import '../services/posts_service.dart';
import 'post_card.dart';
import 'ui.dart';

/// A scrolling, paged list of threads with every action wired up: like, who liked, comment,
/// share, follow, delete and opening the author's profile. Used by the feed, search,
/// a professional's profile and the single-thread screen.
class ThreadList extends StatefulWidget {
  /// Loads a page: [beforeId] is the last thread shown (null for the first page) and
  /// [offset] how many are shown. Newest-first lists page by id, most-reach lists by offset.
  final Future<PostPage?> Function(int? beforeId, int offset) loader;

  /// Shown above the threads and scrolls with them.
  final Widget? header;

  /// Shown when there are no threads.
  final Widget empty;

  /// False on a profile page, where every thread is by the same author.
  final bool linkToAuthor;
  final double bottomPadding;

  const ThreadList({
    super.key,
    required this.loader,
    required this.empty,
    this.header,
    this.linkToAuthor = true,
    this.bottomPadding = 24,
  });

  @override
  State<ThreadList> createState() => ThreadListState();
}

class ThreadListState extends State<ThreadList> {
  final _service = PostsService();
  final _scroll = ScrollController();

  List<Post>? _posts;
  bool _failed = false;
  bool _hasMore = false;
  bool _loadingMore = false;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    reload();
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

  Future<void> reload() async {
    final token = ++_loadToken;
    final page = await widget.loader(null, 0);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _failed = page == null && _posts == null;
      _loadingMore = false;
      if (page != null) {
        _posts = page.posts;
        _hasMore = page.hasMore;
      }
    });
    if (page == null && _posts != null) _toast('Could not refresh threads.', error: true);
  }

  /// Puts a just-published thread at the top.
  void insertTop(Post post) {
    setState(() => (_posts ??= []).insert(0, post));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Applies a follow change made elsewhere (e.g. the profile header) to the listed threads.
  void applyFollow(int authorId, bool following) {
    setState(() {
      for (final p in _posts ?? const <Post>[]) {
        if (p.author.id == authorId) p.author.isFollowing = following;
      }
    });
  }

  void _onScroll() {
    if (_hasMore && !_loadingMore && _scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _loadMore() async {
    final posts = _posts;
    if (posts == null || posts.isEmpty) return;
    final token = _loadToken;
    setState(() => _loadingMore = true);
    final page = await widget.loader(posts.last.id, posts.length);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _loadingMore = false;
      if (page != null) {
        // Reach order can shift between pages (new likes), so skip threads already shown.
        final shown = posts.map((p) => p.id).toSet();
        posts.addAll(page.posts.where((p) => !shown.contains(p.id)));
        _hasMore = page.hasMore;
      }
    });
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

  Future<void> _follow(Post post) async {
    final authorId = post.author.id;
    applyFollow(authorId, true);
    final count = await _service.setFollowing(authorId, true);
    if (!mounted) return;
    if (count == null) {
      applyFollow(authorId, false);
      _toast('Could not follow ${post.author.name}.', error: true);
    } else {
      _toast('Following ${post.author.name}');
    }
  }

  Future<void> _openComments(Post post) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PostCommentsScreen(post: post)));
    if (mounted) setState(() {});
  }

  void _openAuthor(Post post) {
    final authorId = post.author.id;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ThreadProfileScreen(
        userId: authorId,
        onFollowChanged: (following) {
          if (mounted) applyFollow(authorId, following);
        },
      ),
    ));
  }

  void _showLikes(Post post) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ThreadUsersScreen(
        title: 'Liked by',
        emptyText: 'No likes yet.',
        loader: () => _service.likes(post.id),
      ),
    ));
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(onRefresh: reload, child: _body());
  }

  Widget _body() {
    final posts = _posts;
    final header = widget.header;

    // One non-thread child (spinner, error or empty state), kept scrollable for pull-to-refresh.
    Widget single(Widget child) => LayoutBuilder(
          builder: (_, box) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              ?header,
              header == null ? SizedBox(height: box.maxHeight, child: child) : SizedBox(height: 320, child: child),
            ],
          ),
        );

    if (posts == null && !_failed) return single(const Center(child: CircularProgressIndicator()));
    if (posts == null) {
      return single(EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load threads',
        message: 'Check your connection and try again.',
        action: OutlinedButton(onPressed: reload, child: const Text('Retry')),
      ));
    }
    if (posts.isEmpty) return single(widget.empty);

    final offset = header == null ? 0 : 1;
    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: header == null ? 8 : 0, bottom: widget.bottomPadding),
      itemCount: posts.length + offset + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i < offset) return header!;
        final index = i - offset;
        if (index >= posts.length) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final post = posts[index];
        return PostCard(
          key: ValueKey(post.id),
          post: post,
          onLike: () => _toggleLike(post),
          onShowLikes: () => _showLikes(post),
          onComment: () => _openComments(post),
          onShare: () => _share(post),
          onDelete: post.isMine ? () => _delete(post) : null,
          onFollow: widget.linkToAuthor ? () => _follow(post) : null,
          onOpenAuthor: widget.linkToAuthor ? () => _openAuthor(post) : null,
        );
      },
    );
  }
}
