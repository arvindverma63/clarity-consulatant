import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';
import '../models/post_models.dart';
import 'ui.dart';

/// One thread in the feed: author, text, photo and the like / comment / share row.
class PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback? onDelete;
  final VoidCallback? onOpenAuthor;

  /// Shows a "Follow" button while the viewer doesn't follow the author.
  final VoidCallback? onFollow;

  /// Opens the list of people who liked the thread (tap on the like count).
  final VoidCallback? onShowLikes;

  const PostCard({
    super.key,
    required this.post,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    this.onDelete,
    this.onOpenAuthor,
    this.onFollow,
    this.onShowLikes,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final author = post.author;
    final subtitle = [
      if (author.title != null) author.title!,
      postTimeLabel(post.createdAt),
    ].join(' · ');

    return Container(
      decoration: const BoxDecoration(
        color: AppConstants.surface,
        border: Border(bottom: BorderSide(color: AppConstants.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onOpenAuthor,
                    borderRadius: BorderRadius.circular(12),
                    child: Row(
                      children: [
                        AppAvatar(name: author.name, url: author.avatar, size: 42, online: author.isOnline),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(author.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(color: AppConstants.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (onFollow != null && !post.isMine && !author.isFollowing)
                  TextButton(
                    onPressed: onFollow,
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: const Text('Follow'),
                  ),
                if (onDelete != null)
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: const Icon(Icons.more_horiz_rounded, color: AppConstants.textSecondary),
                    onSelected: (_) => onDelete!(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('Delete thread')),
                    ],
                  )
                else
                  const SizedBox(width: 12, height: 48),
              ],
            ),
          ),
          if (post.body.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _ExpandableText(post.body),
            ),
          if (post.hasImage)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _PostImage(post: post),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
            child: Row(
              children: [
                _Action(
                  icon: post.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: post.likedByMe ? AppConstants.callHangup : AppConstants.textSecondary,
                  count: post.likeCount,
                  label: post.likedByMe ? 'Unlike' : 'Like',
                  onTap: onLike,
                  onCountTap: onShowLikes,
                ),
                _Action(
                  icon: Icons.mode_comment_outlined,
                  count: post.commentCount,
                  label: 'Comment',
                  onTap: onComment,
                ),
                _Action(
                  icon: Icons.share_outlined,
                  count: post.shareCount,
                  label: 'Share',
                  onTap: onShare,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int count;
  final String label;
  final VoidCallback onTap;

  /// When set, the count is its own button (e.g. "who liked this").
  final VoidCallback? onCountTap;

  const _Action({
    required this.icon,
    required this.count,
    required this.label,
    required this.onTap,
    this.onCountTap,
    this.color = AppConstants.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final countText = Text(
      _compact(count),
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: color),
    );
    final separateCount = onCountTap != null && count > 0;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 64),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: label,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
                child: Padding(
                  padding: EdgeInsets.only(left: 10, right: separateCount ? 4 : 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 21, color: color),
                      if (count > 0 && !separateCount) ...[const SizedBox(width: 6), countText],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (separateCount)
            Tooltip(
              message: 'See who liked this',
              child: InkWell(
                onTap: onCountTap,
                borderRadius: BorderRadius.circular(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2, right: 10),
                    child: Center(widthFactor: 1, child: countText),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _compact(int n) {
    if (n < 1000) return '$n';
    if (n < 1000000) return '${(n / 1000).toStringAsFixed(n < 10000 ? 1 : 0)}K';
    return '${(n / 1000000).toStringAsFixed(1)}M';
  }
}

/// Long threads are cut to a few lines with a "Show more" toggle.
class _ExpandableText extends StatefulWidget {
  final String text;
  const _ExpandableText(this.text);

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  static const _collapsedLines = 8;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 15, height: 1.45, color: AppConstants.textPrimary);
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _collapsedLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: _expanded ? null : _collapsedLines,
              overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
            if (overflows)
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    _expanded ? 'Show less' : 'Show more',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppConstants.primary),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PostImage extends StatelessWidget {
  final Post post;
  const _PostImage({required this.post});

  @override
  Widget build(BuildContext context) {
    final w = post.imageWidth ?? 4;
    final h = post.imageHeight ?? 3;
    final ratio = h == 0 ? 4 / 3 : (w / h).clamp(0.75, 1.91).toDouble();

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => _PhotoViewer(url: post.imageUrl!)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: ratio,
          child: CachedNetworkImage(
            imageUrl: post.imageUrl!,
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

class _PhotoViewer extends StatelessWidget {
  final String url;
  const _PhotoViewer({required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
      body: Center(
        child: InteractiveViewer(
          maxScale: 4,
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.contain,
            placeholder: (_, _) => const CircularProgressIndicator(color: Colors.white),
            errorWidget: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
          ),
        ),
      ),
    );
  }
}
