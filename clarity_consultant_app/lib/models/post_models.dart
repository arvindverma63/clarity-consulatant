// Threads: public posts by consultants, with likes, comments (replies, GIFs), shares,
// follows and activity notifications.

bool _truthy(dynamic v) => v == true || v == 1 || v == '1';
int _int(dynamic v) => int.tryParse('$v') ?? 0;
int? _intOrNull(dynamic v) => v == null ? null : int.tryParse('$v');
DateTime? _time(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
String? _text(dynamic v) => v is String && v.isNotEmpty ? v : null;
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class PostAuthor {
  final int id;
  final String name;
  final String? avatar;
  final String? title;
  final bool isOnline;

  /// Whether the signed-in user follows this consultant.
  bool isFollowing;

  PostAuthor({
    required this.id,
    required this.name,
    this.avatar,
    this.title,
    this.isOnline = false,
    this.isFollowing = false,
  });

  factory PostAuthor.fromJson(Map<String, dynamic> j) => PostAuthor(
        id: _int(j['id']),
        name: '${j['name'] ?? ''}',
        avatar: _text(j['avatar']),
        title: _text(j['title']),
        isOnline: _truthy(j['is_online']),
        isFollowing: _truthy(j['is_following']),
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

  /// Likes + 2 x comments + 3 x shares, as computed by the server.
  final int reach;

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
    this.reach = 0,
    this.likeCount = 0,
    this.commentCount = 0,
    this.shareCount = 0,
    this.likedByMe = false,
  });

  bool get hasImage => imageUrl != null;

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: _int(j['id']),
        body: '${j['body'] ?? ''}',
        author: PostAuthor.fromJson(_map(j['author'])),
        imageUrl: _text(j['image_url']),
        imageWidth: _intOrNull(j['image_w']),
        imageHeight: _intOrNull(j['image_h']),
        isMine: _truthy(j['is_mine']),
        createdAt: _time(j['created_at']),
        reach: _int(j['reach']),
        likeCount: _int(j['like_count']),
        commentCount: _int(j['comment_count']),
        shareCount: _int(j['share_count']),
        likedByMe: _truthy(j['liked_by_me']),
      );
}

class PostComment {
  final int id;
  final int postId;

  /// Set on replies: the top-level comment this one belongs to.
  final int? parentId;
  final String body;

  /// GIF or photo attached to the comment.
  final String? imageUrl;
  final int? imageWidth;
  final int? imageHeight;

  final int userId;
  final String userName;
  final String? userAvatar;
  final String userRole;

  /// Written by the thread's author.
  final bool isAuthor;
  final bool canDelete;
  final DateTime? createdAt;

  // Change as the user likes or unlikes the comment.
  int likeCount;
  bool likedByMe;

  /// Replies, oldest first (top-level comments only).
  final List<PostComment> replies;

  PostComment({
    required this.id,
    required this.postId,
    required this.body,
    required this.userId,
    required this.userName,
    this.parentId,
    this.imageUrl,
    this.imageWidth,
    this.imageHeight,
    this.userAvatar,
    this.userRole = 'client',
    this.isAuthor = false,
    this.canDelete = false,
    this.createdAt,
    this.likeCount = 0,
    this.likedByMe = false,
    List<PostComment>? replies,
  }) : replies = replies ?? [];

  bool get isConsultant => userRole == 'consultant';

  factory PostComment.fromJson(Map<String, dynamic> j) {
    final user = _map(j['user']);
    return PostComment(
      id: _int(j['id']),
      postId: _int(j['post_id']),
      parentId: _intOrNull(j['parent_id']),
      body: '${j['body'] ?? ''}',
      imageUrl: _text(j['image_url']),
      imageWidth: _intOrNull(j['image_w']),
      imageHeight: _intOrNull(j['image_h']),
      userId: _int(user['id']),
      userName: '${user['name'] ?? ''}',
      userAvatar: _text(user['avatar']),
      userRole: '${user['role'] ?? 'client'}',
      isAuthor: _truthy(j['is_author']),
      canDelete: _truthy(j['can_delete']),
      createdAt: _time(j['created_at']),
      likeCount: _int(j['like_count']),
      likedByMe: _truthy(j['liked_by_me']),
      replies: ((j['replies'] as List?) ?? []).map((e) => PostComment.fromJson(_map(e))).toList(),
    );
  }
}

/// A person in a list: who liked a thread, followers, following.
class ThreadUser {
  final int id;
  final String name;
  final String? avatar;
  final String? title;
  final String role;
  final bool isMe;
  bool isFollowing;

  ThreadUser({
    required this.id,
    required this.name,
    this.avatar,
    this.title,
    this.role = 'client',
    this.isMe = false,
    this.isFollowing = false,
  });

  bool get isConsultant => role == 'consultant';

  factory ThreadUser.fromJson(Map<String, dynamic> j) => ThreadUser(
        id: _int(j['id']),
        name: '${j['name'] ?? ''}',
        avatar: _text(j['avatar']),
        title: _text(j['title']),
        role: '${j['role'] ?? 'client'}',
        isMe: _truthy(j['is_me']),
        isFollowing: _truthy(j['is_following']),
      );
}

/// A professional's public page: details plus thread and follower counts.
class ThreadProfile {
  final int id;
  final String name;
  final String? avatar;
  final String? title;
  final String? category;
  final String? bio;
  final String role;
  final bool isOnline;
  final bool isMe;
  final int postCount;
  final int followingCount;
  int followerCount;
  bool isFollowing;

  ThreadProfile({
    required this.id,
    required this.name,
    this.avatar,
    this.title,
    this.category,
    this.bio,
    this.role = 'client',
    this.isOnline = false,
    this.isMe = false,
    this.postCount = 0,
    this.followingCount = 0,
    this.followerCount = 0,
    this.isFollowing = false,
  });

  bool get isConsultant => role == 'consultant';

  factory ThreadProfile.fromJson(Map<String, dynamic> j) => ThreadProfile(
        id: _int(j['id']),
        name: '${j['name'] ?? ''}',
        avatar: _text(j['avatar']),
        title: _text(j['title']),
        category: _text(j['category']),
        bio: _text(j['bio']),
        role: '${j['role'] ?? 'client'}',
        isOnline: _truthy(j['is_online']),
        isMe: _truthy(j['is_me']),
        postCount: _int(j['post_count']),
        followingCount: _int(j['following_count']),
        followerCount: _int(j['follower_count']),
        isFollowing: _truthy(j['is_following']),
      );
}

/// One row of thread activity, e.g. "Asha liked your thread".
class ThreadNotification {
  final int id;

  /// like, comment, reply, follow or new_post.
  final String type;

  /// What happened, without the actor's name: "liked your thread".
  final String text;
  final int actorId;
  final String actorName;
  final String? actorAvatar;
  final String actorRole;
  final int? postId;
  final String? preview;
  final bool read;
  final DateTime? createdAt;

  const ThreadNotification({
    required this.id,
    required this.type,
    required this.text,
    required this.actorId,
    required this.actorName,
    this.actorAvatar,
    this.actorRole = 'client',
    this.postId,
    this.preview,
    this.read = false,
    this.createdAt,
  });

  factory ThreadNotification.fromJson(Map<String, dynamic> j) {
    final actor = _map(j['actor']);
    return ThreadNotification(
      id: _int(j['id']),
      type: '${j['type'] ?? ''}',
      text: '${j['text'] ?? ''}',
      actorId: _int(actor['id']),
      actorName: '${actor['name'] ?? ''}',
      actorAvatar: _text(actor['avatar']),
      actorRole: '${actor['role'] ?? 'client'}',
      postId: _intOrNull(j['post_id']),
      preview: _text(j['preview']),
      read: _truthy(j['read']),
      createdAt: _time(j['created_at']),
    );
  }
}

/// A GIF from the search, ready to attach to a comment.
class GifItem {
  final String previewUrl;
  final String url;
  final int width;
  final int height;

  const GifItem({required this.previewUrl, required this.url, this.width = 0, this.height = 0});

  factory GifItem.fromJson(Map<String, dynamic> j) => GifItem(
        previewUrl: '${j['preview_url'] ?? ''}',
        url: '${j['url'] ?? ''}',
        width: _int(j['width']),
        height: _int(j['height']),
      );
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

/// "1 follower" / "3 followers".
String countLabel(int n, String singular, [String? plural]) => '$n ${n == 1 ? singular : (plural ?? '${singular}s')}';
