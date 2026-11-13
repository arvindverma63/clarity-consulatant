import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/posts_service.dart';
import '../widgets/gif_picker.dart';
import '../widgets/ui.dart';
import 'thread_profile_screen.dart';

/// Comments on one thread, with replies and GIFs.
/// Updates [post].commentCount as comments are added or removed.
class PostCommentsScreen extends StatefulWidget {
  final Post post;
  const PostCommentsScreen({super.key, required this.post});

  @override
  State<PostCommentsScreen> createState() => _PostCommentsScreenState();
}

class _PostCommentsScreenState extends State<PostCommentsScreen> {
  final _service = PostsService();
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  List<PostComment>? _comments;
  bool _failed = false;
  bool _hasMore = false;
  bool _loadingEarlier = false;
  bool _sending = false;

  /// The comment being replied to (a top-level comment or one of its replies).
  PostComment? _replyTo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: AppConstants.callHangup));
  }

  String _name(PostComment c) => c.userName.trim().isEmpty ? 'User' : c.userName.trim();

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

  void _startReply(PostComment comment) {
    setState(() => _replyTo = comment);
    _focus.requestFocus();
  }

  Future<void> _pickGif() async {
    if (_sending) return;
    final pick = await showGifPicker(context);
    if (pick == null || !mounted) return;
    await _send(gif: pick.gif, imageBase64: pick.imageBase64);
  }

  Future<void> _send({GifItem? gif, String? imageBase64}) async {
    final hasMedia = gif != null || imageBase64 != null;
    final text = _input.text.trim();
    if ((text.isEmpty && !hasMedia) || _sending) return;

    final replyTo = _replyTo;
    setState(() => _sending = true);
    final (comment, total, error) = await _service.addComment(
      widget.post.id,
      text,
      parentId: replyTo?.id,
      gif: gif,
      imageBase64: imageBase64,
    );
    if (!mounted) return;

    final comments = _comments ??= [];
    PostComment? parent;
    if (comment?.parentId != null) {
      for (final c in comments) {
        if (c.id == comment!.parentId) parent = c;
      }
    }
    setState(() {
      _sending = false;
      if (comment == null) return;
      _input.clear();
      _replyTo = null;
      if (parent != null) {
        parent.replies.add(comment);
      } else if (comment.parentId == null) {
        comments.add(comment);
      }
      widget.post.commentCount = total ?? widget.post.commentCount + 1;
    });
    if (comment == null) {
      _toast(error ?? 'Could not comment');
      return;
    }
    if (comment.parentId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });
    } else if (parent == null) {
      _load(); // the parent isn't on screen (earlier page); refresh to stay accurate
    }
  }

  Future<void> _delete(PostComment comment) async {
    final hasReplies = comment.replies.isNotEmpty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this comment?'),
        content: hasReplies ? Text('Its ${countLabel(comment.replies.length, 'reply', 'replies')} will be deleted too.') : null,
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
    final (total, error) = await _service.deleteComment(comment.id);
    if (!mounted) return;
    if (error != null) {
      _toast(error);
      return;
    }
    setState(() {
      final comments = _comments ?? [];
      if (comment.parentId == null) {
        comments.remove(comment);
      } else {
        for (final c in comments) {
          c.replies.remove(comment);
        }
      }
      if (_replyTo == comment || (_replyTo != null && comment.replies.contains(_replyTo))) _replyTo = null;
      if (total != null) widget.post.commentCount = total;
    });
  }

  void _openProfile(PostComment comment) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ThreadProfileScreen(userId: comment.userId)));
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

    final offset = _hasMore ? 1 : 0;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: comments.length + offset,
      itemBuilder: (context, i) {
        if (i < offset) {
          return Center(
            child: _loadingEarlier
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : TextButton(onPressed: _loadEarlier, child: const Text('Show earlier comments')),
          );
        }
        final c = comments[i - offset];
        return Column(
          key: ValueKey(c.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tile(c),
            for (final r in c.replies)
              Padding(
                key: ValueKey(r.id),
                padding: const EdgeInsets.only(left: 48),
                child: _tile(r, reply: true),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(PostComment c, {bool reply = false}) => _CommentTile(
        comment: c,
        name: _name(c),
        avatarSize: reply ? 28 : 36,
        highlighted: _replyTo == c,
        onReply: () => _startReply(c),
        onDelete: c.canDelete ? () => _delete(c) : null,
        onOpenProfile: c.isConsultant ? () => _openProfile(c) : null,
      );

  Widget _composer() {
    final replyTo = _replyTo;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppConstants.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (replyTo != null)
              Container(
                color: AppConstants.background,
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Replying to ${_name(replyTo)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cancel reply',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _replyTo = null),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Add a GIF',
                    onPressed: _sending ? null : _pickGif,
                    icon: const Icon(Icons.gif_box_outlined),
                    color: AppConstants.textSecondary,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: replyTo == null ? 'Add a comment' : 'Write a reply',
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
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final PostComment comment;
  final String name;
  final double avatarSize;
  final bool highlighted;
  final VoidCallback onReply;
  final VoidCallback? onDelete;
  final VoidCallback? onOpenProfile;

  const _CommentTile({
    required this.comment,
    required this.name,
    required this.avatarSize,
    required this.highlighted,
    required this.onReply,
    this.onDelete,
    this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const linkStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppConstants.textSecondary);

    return Container(
      color: highlighted ? AppConstants.primarySoft : null,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onOpenProfile,
            child: AppAvatar(name: name, url: comment.userAvatar, size: avatarSize),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        onTap: onOpenProfile,
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall),
                      ),
                    ),
                    if (comment.isAuthor) ...[
                      const SizedBox(width: 6),
                      const Tag('Author'),
                    ] else if (comment.isConsultant) ...[
                      const SizedBox(width: 6),
                      const Tag('Professional', color: AppConstants.secondary),
                    ],
                    const SizedBox(width: 8),
                    Text(
                      postTimeLabel(comment.createdAt),
                      style: textTheme.bodySmall?.copyWith(color: AppConstants.textMuted),
                    ),
                  ],
                ),
                if (comment.body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      comment.body,
                      style: const TextStyle(fontSize: 15, height: 1.4, color: AppConstants.textPrimary),
                    ),
                  ),
                if (comment.imageUrl != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: _CommentImage(comment: comment),
                  ),
                Row(
                  children: [
                    InkWell(
                      onTap: onReply,
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(0, 10, 16, 10),
                        child: Text('Reply', style: linkStyle),
                      ),
                    ),
                    if (onDelete != null)
                      InkWell(
                        onTap: onDelete,
                        child: const Padding(
                          padding: EdgeInsets.fromLTRB(0, 10, 16, 10),
                          child: Text('Delete', style: linkStyle),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// GIF or photo inside a comment, sized from the stored dimensions.
class _CommentImage extends StatelessWidget {
  final PostComment comment;
  const _CommentImage({required this.comment});

  @override
  Widget build(BuildContext context) {
    final w = comment.imageWidth ?? 4;
    final h = comment.imageHeight ?? 3;
    final ratio = (w <= 0 || h <= 0) ? 4 / 3 : (w / h).clamp(0.6, 2.0).toDouble();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 200, maxHeight: 240),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: ratio,
          child: CachedNetworkImage(
            imageUrl: comment.imageUrl!,
            fit: BoxFit.cover,
            placeholder: (_, _) => Container(color: AppConstants.divider),
            errorWidget: (_, _, _) => Container(
              color: AppConstants.divider,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined, color: AppConstants.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}
