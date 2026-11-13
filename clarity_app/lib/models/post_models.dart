// Threads: public posts by consultants, with likes, comments and shares.

bool _truthy(dynamic v) => v == true || v == 1 || v == '1';
int _int(dynamic v) => int.tryParse('$v') ?? 0;
DateTime? _time(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
String? _text(dynamic v) => v is String && v.isNotEmpty ? v : null;

class PostAuthor {
  final int id;
  final String name;
  final String? avatar;
  final String? title;
  final bool isOnline;

  const PostAuthor({required this.id, required this.name, this.avatar, this.title, this.isOnline = false});

  factory PostAuthor.fromJson(Map<String, dynamic> j) => PostAuthor(
        id: _int(j['id']),
        name: '${j['name'] ?? ''}',
        avatar: _text(j['avatar']),
        title: _text(j['title']),
        isOnline: _truthy(j['is_online']),
      );
}

class Post {
  final int id;
  final String body;
  final String? imageUrl;
  final int? imageWidth;
  final int? imageHeight;
  final PostAuthor author;
  final bool isMine;
  final DateTime? createdAt;

  // Change as the user interacts with the thread.
  int likeCount;
  int commentCount;
  int shareCount;
  bool likedByMe;

  Post({
    required this.id,
    required this.body,
    required this.author,
    this.imageUrl,
    this.imageWidth,
    this.imageHeight,
    this.isMine = false,
    this.createdAt,
    this.likeCount = 0,
    this.commentCount = 0,
    this.shareCount = 0,
    this.likedByMe = false,
  });

  bool get hasImage => imageUrl != null;

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: _int(j['id']),
        body: '${j['body'] ?? ''}',
        author: PostAuthor.fromJson(Map<String, dynamic>.from(j['author'] ?? {})),
        imageUrl: _text(j['image_url']),
        imageWidth: j['image_w'] == null ? null : _int(j['image_w']),
        imageHeight: j['image_h'] == null ? null : _int(j['image_h']),
        isMine: _truthy(j['is_mine']),
        createdAt: _time(j['created_at']),
        likeCount: _int(j['like_count']),
        commentCount: _int(j['comment_count']),
        shareCount: _int(j['share_count']),
        likedByMe: _truthy(j['liked_by_me']),
      );
}

class PostComment {
  final int id;
  final int postId;
  final String body;
  final int userId;
  final String userName;
  final String? userAvatar;

  /// Written by the thread's author.
  final bool isAuthor;
  final bool canDelete;
  final DateTime? createdAt;

  const PostComment({
    required this.id,
    required this.postId,
    required this.body,
    required this.userId,
    required this.userName,
    this.userAvatar,
    this.isAuthor = false,
    this.canDelete = false,
    this.createdAt,
  });

  factory PostComment.fromJson(Map<String, dynamic> j) {
    final user = Map<String, dynamic>.from(j['user'] ?? {});
    return PostComment(
      id: _int(j['id']),
      postId: _int(j['post_id']),
      body: '${j['body'] ?? ''}',
      userId: _int(user['id']),
      userName: '${user['name'] ?? ''}',
      userAvatar: _text(user['avatar']),
      isAuthor: _truthy(j['is_author']),
      canDelete: _truthy(j['can_delete']),
      createdAt: _time(j['created_at']),
    );
  }
}

/// Short relative time for a thread or comment: "now", "5m", "3h", "2d", then a date.
String postTimeLabel(DateTime? t) {
  if (t == null) return '';
  final diff = DateTime.now().difference(t);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inHours < 1) return '${diff.inMinutes}m';
  if (diff.inDays < 1) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final year = t.year == DateTime.now().year ? '' : ' ${t.year}';
  return '${t.day} ${months[t.month - 1]}$year';
}
