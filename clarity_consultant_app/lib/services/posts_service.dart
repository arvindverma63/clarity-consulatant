import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../models/post_models.dart';
import 'api_service.dart';

/// Threads API client. Threads, likes and comments are stored on our server.
class PostsService {
  static final PostsService _instance = PostsService._internal();
  factory PostsService() => _instance;
  PostsService._internal();

  static const _networkError = 'Network error. Check your connection.';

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

  /// Newest-first page of threads. [mine] = only the signed-in consultant's threads.
  /// Returns null when the request failed.
  Future<({List<Post> posts, bool hasMore})?> feed({int? beforeId, bool mine = false}) async {
    try {
      final data = _decode(await http
          .get(
            _uri('index.php', {
              if (beforeId != null) 'before_id': '$beforeId',
              if (mine) 'mine': '1',
            }),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 30)));
      if (data['success'] != true) return null;
      final d = data['data'];
      return (
        posts: (d['posts'] as List).map((e) => Post.fromJson(Map<String, dynamic>.from(e))).toList(),
        hasMore: d['has_more'] == true,
      );
    } catch (e) {
      debugPrint('threads feed error: $e');
      return null;
    }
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

  /// Newest comments, oldest-first. Use [beforeId] to load earlier ones.
  Future<({List<PostComment> comments, bool hasMore, int total})?> comments(int postId, {int? beforeId}) async {
    try {
      final data = _decode(await http
          .get(
            _uri('comments.php', {'post_id': '$postId', if (beforeId != null) 'before_id': '$beforeId'}),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 30)));
      if (data['success'] != true) return null;
      final d = data['data'];
      return (
        comments: (d['comments'] as List).map((e) => PostComment.fromJson(Map<String, dynamic>.from(e))).toList(),
        hasMore: d['has_more'] == true,
        total: int.tryParse('${d['comment_count']}') ?? 0,
      );
    } catch (e) {
      debugPrint('thread comments error: $e');
      return null;
    }
  }

  Future<(PostComment?, String?)> addComment(int postId, String body) async {
    try {
      final data = await _post('comments.php', {'post_id': postId, 'body': body});
      if (data['success'] != true) return (null, '${data['message'] ?? 'Could not comment'}');
      return (PostComment.fromJson(Map<String, dynamic>.from(data['data']['comment'])), null);
    } catch (e) {
      return (null, _networkError);
    }
  }

  /// Returns an error text, or null on success.
  Future<String?> deletePost(int postId) => _delete({'post_id': postId});

  Future<String?> deleteComment(int commentId) => _delete({'comment_id': commentId});

  Future<String?> _delete(Map<String, dynamic> body) async {
    try {
      final data = await _post('delete.php', body);
      return data['success'] == true ? null : '${data['message'] ?? 'Could not delete'}';
    } catch (e) {
      return _networkError;
    }
  }

  /// Counts a share; failures are ignored (the share itself already happened).
  Future<void> recordShare(int postId) async {
    try {
      await _post('share.php', {'post_id': postId});
    } catch (_) {}
  }
}
