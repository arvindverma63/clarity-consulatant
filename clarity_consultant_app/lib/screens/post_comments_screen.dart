import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/posts_service.dart';
import '../widgets/ui.dart';

/// Comments on one thread. Updates [post].commentCount as comments are added or removed.
class PostCommentsScreen extends StatefulWidget {
  final Post post;
  const PostCommentsScreen({super.key, required this.post});

  @override
  State<PostCommentsScreen> createState() => _PostCommentsScreenState();
}

class _PostCommentsScreenState extends State<PostCommentsScreen> {
  final _service = PostsService();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  List<PostComment>? _comments;
  bool _failed = false;
  bool _hasMore = false;
  bool _loadingEarlier = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: AppConstants.callHangup));
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final page = await _service.comments(widget.post.id);
    if (!mounted) return;
    setState(() {
      if (page == null) {
        _failed = _comments == null;
        return;
      }
      _comments = page.comments;
      _hasMore = page.hasMore;
      widget.post.commentCount = page.total;
    });
  }

  Future<void> _loadEarlier() async {
    final comments = _comments;
    if (comments == null || comments.isEmpty || _loadingEarlier) return;
    setState(() => _loadingEarlier = true);
    final page = await _service.comments(widget.post.id, beforeId: comments.first.id);
    if (!mounted) return;
    setState(() {
      _loadingEarlier = false;
      if (page != null) {
        comments.insertAll(0, page.comments);
        _hasMore = page.hasMore;
      }
    });
    if (page == null) _toast('Could not load earlier comments.');
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final (comment, error) = await _service.addComment(widget.post.id, text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (comment != null) {
        _input.clear();
        (_comments ??= []).add(comment);
        widget.post.commentCount++;
      }
    });
    if (comment == null) {
      _toast(error ?? 'Could not comment');
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _delete(PostComment comment) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this comment?'),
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
    final error = await _service.deleteComment(comment.id);
    if (!mounted) return;
    if (error != null) {
      _toast(error);
      return;
    }
    setState(() {
      if (_comments?.remove(comment) == true && widget.post.commentCount > 0) widget.post.commentCount--;
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.post.commentCount;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(count > 0 ? 'Comments ($count)' : 'Comments')),
      body: Column(
        children: [
          Expanded(child: _list()),
          _composer(),
        ],
      ),
    );
  }

  Widget _list() {
    final comments = _comments;
    if (comments == null && !_failed) return const Center(child: CircularProgressIndicator());
    if (comments == null) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load comments',
        message: 'Check your connection and try again.',
        action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
      );
    }
    if (comments.isEmpty) {
      return const EmptyState(
        icon: Icons.mode_comment_outlined,
        title: 'No comments yet',
        message: 'Be the first to comment on this thread.',
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: comments.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (_hasMore && i == 0) {
          return Center(
            child: _loadingEarlier
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : TextButton(onPressed: _loadEarlier, child: const Text('Show earlier comments')),
          );
        }
        final c = comments[i - (_hasMore ? 1 : 0)];
        return _CommentTile(key: ValueKey(c.id), comment: c, onDelete: c.canDelete ? () => _delete(c) : null);
      },
    );
  }

  Widget _composer() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppConstants.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Add a comment',
                    counterText: '',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Send',
                onPressed: _input.text.trim().isEmpty || _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_rounded),
                color: AppConstants.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final PostComment comment;
  final VoidCallback? onDelete;
  const _CommentTile({super.key, required this.comment, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = comment.userName.trim().isEmpty ? 'User' : comment.userName.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppAvatar(name: name, url: comment.userAvatar, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall),
                    ),
                    if (comment.isAuthor) ...[
                      const SizedBox(width: 6),
                      const Tag('Author'),
                    ],
                    const SizedBox(width: 8),
                    Text(
                      postTimeLabel(comment.createdAt),
                      style: textTheme.bodySmall?.copyWith(color: AppConstants.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  comment.body,
                  style: const TextStyle(fontSize: 15, height: 1.4, color: AppConstants.textPrimary),
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete comment',
              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppConstants.textMuted),
              onPressed: onDelete,
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}
