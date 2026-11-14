import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../models/post_models.dart';
import 'api_service.dart';

typedef PostPage = ({List<Post> posts, bool hasMore});

/// Thread order: newest first, or most reach (likes, comments, shares) first.
enum ThreadSort { latest, top }

/// Only threads posted in this time; [all] = no limit. Names match the API values.
enum ThreadPeriod { day, week, month, all }

/// Threads API client. Threads, likes, comments, follows and notifications are stored on our server.
class PostsService {
  static final PostsService _instance = PostsService._internal();
  factory PostsService() => _instance;
  PostsService._internal();

  static const _networkError = 'Network error. Check your connection.';

  /// Unread thread notifications, for badges.
  final ValueNotifier<int> unreadNotifications = ValueNotifier<int>(0);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (ApiService().token != null) 'Authorization': 'Bearer ${ApiService().token}',
      };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('${AppConstants.apiBaseUrl}/api/posts/$path').replace(queryParameters: query);

  Map<String, dynamic> _decode(http.Response r) {
    try {
      final data = jsonDecode(r.body);
      if (data is Map<String, dynamic>) return data;
    } catch (_) {}
    return {'success': false, 'message': 'Unexpected server response (HTTP ${r.statusCode}).'};
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body, {int timeoutSeconds = 30}) async =>
      _decode(await http
          .post(_uri(path), headers: _headers, body: jsonEncode(body))
          .timeout(Duration(seconds: timeoutSeconds)));

  /// The response's `data` map, or null when the request failed.
  Future<Map<String, dynamic>?> _get(String path, [Map<String, String>? query]) async {
    try {
      final data = _decode(await http.get(_uri(path, query), headers: _headers).timeout(const Duration(seconds: 30)));
      if (data['success'] != true || data['data'] is! Map) return null;
      return Map<String, dynamic>.from(data['data']);
    } catch (e) {
      debugPrint('threads GET $path error: $e');
      return null;
    }
  }

  List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) parse) =>
      ((raw as List?) ?? []).map((e) => parse(Map<String, dynamic>.from(e))).toList();

  // ---------------------------------------------------------------------------
  // Threads
  // ---------------------------------------------------------------------------

  /// A page of threads; null when the request failed.
  /// [mine] = the signed-in consultant's threads, [following] = consultants the user follows,
  /// [consultantId] = one consultant's threads, [query] = search text.
  /// [sort]: newest first, or most reach first (paged with [offset] instead of [beforeId]).
  /// [period]: only threads from the last day, week or month.
  Future<PostPage?> feed({
    int? beforeId,
    int offset = 0,
    bool mine = false,
    bool following = false,
    int? consultantId,
    String? query,
    ThreadSort sort = ThreadSort.latest,
    ThreadPeriod period = ThreadPeriod.all,
  }) async {
    final d = await _get('index.php', {
      if (sort == ThreadSort.top) ...{'sort': 'top', 'offset': '$offset'} else if (beforeId != null) 'before_id': '$beforeId',
      if (period != ThreadPeriod.all) 'period': period.name,
      if (mine) 'mine': '1',
      if (following) 'following': '1',
      if (consultantId != null) 'consultant_id': '$consultantId',
      if (query != null && query.isNotEmpty) 'q': query,
    });
    if (d == null) return null;
    return (posts: _list(d['posts'], Post.fromJson), hasMore: d['has_more'] == true);
  }

  /// One thread as a page, for screens that show a single thread.
  Future<PostPage?> single(int postId) async {
    final d = await _get('index.php', {'post_id': '$postId'});
    if (d == null) return null;
    return (posts: _list(d['posts'], Post.fromJson), hasMore: false);
  }

  /// Publishes a thread with text and/or a photo (base64). Consultants only.
  Future<(Post?, String?)> create(String body, {String? imageBase64}) async {
    try {
      final data = await _post('create.php', {'body': body, 'image_base64': ?imageBase64}, timeoutSeconds: 90);
      if (data['success'] != true) return (null, '${data['message'] ?? 'Could not post'}');
      return (Post.fromJson(Map<String, dynamic>.from(data['data']['post'])), null);
    } catch (e) {
      debugPrint('thread create error: $e');
      return (null, _networkError);
    }
  }

  /// Returns the new like count, or null when the request failed.
  Future<int?> setLiked(int postId, bool liked) async {
    try {
      final data = await _post('like.php', {'post_id': postId, 'liked': liked});
      if (data['success'] != true) return null;
      return int.tryParse('${data['data']['like_count']}');
    } catch (e) {
      return null;
    }
  }

  Future<List<ThreadUser>?> likes(int postId) async {
    final d = await _get('likes.php', {'post_id': '$postId'});
    return d == null ? null : _list(d['users'], ThreadUser.fromJson);
  }

  /// Returns an error text, or null on success.
  Future<String?> deletePost(int postId) => _delete({'post_id': postId});

  /// Counts a share; failures are ignored (the share itself already happened).
  Future<void> recordShare(int postId) async {
    try {
      await _post('share.php', {'post_id': postId});
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Comments
  // ---------------------------------------------------------------------------

  /// Top-level comments with their replies. Newest: the latest page, shown oldest-first
  /// (use [beforeId] to load earlier ones). Top: most-liked first (use [offset] for more).
  Future<({List<PostComment> comments, bool hasMore, int total})?> comments(
    int postId, {
    int? beforeId,
    bool top = false,
    int offset = 0,
  }) async {
    final d = await _get('comments.php', {
      'post_id': '$postId',
      if (top) ...{'sort': 'top', 'offset': '$offset'} else if (beforeId != null) 'before_id': '$beforeId',
    });
    if (d == null) return null;
    return (
      comments: _list(d['comments'], PostComment.fromJson),
      hasMore: d['has_more'] == true,
      total: int.tryParse('${d['comment_count']}') ?? 0,
    );
  }

  /// Adds a comment or, with [parentId], a reply. Attach a searched [gif] or a GIF/photo
  /// from the phone ([imageBase64]). Returns the comment and the thread's new comment count.
  Future<(PostComment?, int?, String?)> addComment(
    int postId,
    String body, {
    int? parentId,
    GifItem? gif,
    String? imageBase64,
  }) async {
    try {
      final data = await _post(
        'comments.php',
        {
          'post_id': postId,
          'body': body,
          'parent_id': ?parentId,
          if (gif != null) ...{'gif_url': gif.url, 'gif_w': gif.width, 'gif_h': gif.height},
          'image_base64': ?imageBase64,
        },
        timeoutSeconds: imageBase64 == null ? 30 : 90,
      );
      if (data['success'] != true) return (null, null, '${data['message'] ?? 'Could not comment'}');
      return (
        PostComment.fromJson(Map<String, dynamic>.from(data['data']['comment'])),
        int.tryParse('${data['data']['comment_count']}'),
        null,
      );
    } catch (e) {
      return (null, null, _networkError);
    }
  }

  /// Returns the comment's new like count, or null when the request failed.
  Future<int?> setCommentLiked(int commentId, bool liked) async {
    try {
      final data = await _post('comment_like.php', {'comment_id': commentId, 'liked': liked});
      if (data['success'] != true) return null;
      return int.tryParse('${data['data']['like_count']}');
    } catch (e) {
      return null;
    }
  }

  /// Deletes a comment (and its replies). Returns the new comment count, or an error text.
  Future<(int?, String?)> deleteComment(int commentId) async {
    try {
      final data = await _post('delete.php', {'comment_id': commentId});
      if (data['success'] != true) return (null, '${data['message'] ?? 'Could not delete'}');
      return (int.tryParse('${data['data']['comment_count']}'), null);
    } catch (e) {
      return (null, _networkError);
    }
  }

  Future<String?> _delete(Map<String, dynamic> body) async {
    try {
      final data = await _post('delete.php', body);
      return data['success'] == true ? null : '${data['message'] ?? 'Could not delete'}';
    } catch (e) {
      return _networkError;
    }
  }

  /// GIF search (trending when [query] is empty). `configured` is false when the server
  /// has no Giphy key; null when the request failed.
  Future<({bool configured, List<GifItem> gifs})?> gifs(String query) async {
    final d = await _get('gifs.php', {if (query.isNotEmpty) 'q': query});
    if (d == null) return null;
    return (configured: d['configured'] == true, gifs: _list(d['gifs'], GifItem.fromJson));
  }

  // ---------------------------------------------------------------------------
  // Follows and profiles
  // ---------------------------------------------------------------------------

  /// Returns the consultant's new follower count, or null when the request failed.
  Future<int?> setFollowing(int userId, bool follow) async {
    try {
      final data = await _post('follow.php', {'user_id': userId, 'follow': follow});
      if (data['success'] != true) return null;
      return int.tryParse('${data['data']['follower_count']}');
    } catch (e) {
      return null;
    }
  }

  Future<List<ThreadUser>?> followers(int userId) => _follows(userId, 'followers');

  Future<List<ThreadUser>?> following(int userId) => _follows(userId, 'following');

  Future<List<ThreadUser>?> _follows(int userId, String type) async {
    final d = await _get('follows.php', {'user_id': '$userId', 'type': type});
    return d == null ? null : _list(d['users'], ThreadUser.fromJson);
  }

  Future<ThreadProfile?> profile(int userId) async {
    final d = await _get('profile.php', {'user_id': '$userId'});
    return d == null || d['profile'] is! Map ? null : ThreadProfile.fromJson(Map<String, dynamic>.from(d['profile']));
  }

  // ---------------------------------------------------------------------------
  // Notifications
  // ---------------------------------------------------------------------------

  Future<({List<ThreadNotification> items, bool hasMore})?> notifications({int? beforeId}) async {
    final d = await _get('notifications.php', {if (beforeId != null) 'before_id': '$beforeId'});
    if (d == null) return null;
    return (items: _list(d['notifications'], ThreadNotification.fromJson), hasMore: d['has_more'] == true);
  }

  /// Refreshes [unreadNotifications] from the server.
  Future<void> refreshUnread() async {
    if (ApiService().token == null) return;
    final d = await _get('notifications.php', {'count_only': '1'});
    if (d != null) unreadNotifications.value = int.tryParse('${d['unread_count']}') ?? 0;
  }

  Future<void> markNotificationsRead() async {
    try {
      final data = await _post('notifications.php', {});
      if (data['success'] == true) unreadNotifications.value = 0;
    } catch (_) {}
  }
}
