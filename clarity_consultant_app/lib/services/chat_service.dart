import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../models/chat_models.dart';
import 'api_service.dart';

/// Chat API client + in-app events.
/// Messages are stored on our server; FCM pushes only signal that something new arrived.
class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  /// Fires with the conversation id whenever a chat push arrives (foreground).
  final StreamController<int> _incoming = StreamController<int>.broadcast();
  Stream<int> get incoming => _incoming.stream;

  /// Total unread messages, for badges in menus.
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  /// Conversation currently on screen (no local notification for it).
  int? activeConversationId;

  void notifyIncoming(int conversationId) => _incoming.add(conversationId);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (ApiService().token != null) 'Authorization': 'Bearer ${ApiService().token}',
      };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('${AppConstants.apiBaseUrl}/api/chat/$path').replace(queryParameters: query);

  Map<String, dynamic> _decode(http.Response r) {
    try {
      final data = jsonDecode(r.body);
      if (data is Map<String, dynamic>) return data;
    } catch (_) {}
    return {'success': false, 'message': 'Unexpected server response (HTTP ${r.statusCode}).'};
  }

  Future<List<ChatConversation>?> conversations() async {
    try {
      final data = _decode(await http.get(_uri('conversations.php'), headers: _headers));
      if (data['success'] != true) return null;
      unreadCount.value = int.tryParse('${data['data']['total_unread'] ?? 0}') ?? 0;
      return (data['data']['conversations'] as List)
          .map((e) => ChatConversation.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      debugPrint('chat conversations error: $e');
      return null;
    }
  }

  /// Opens (or creates) the conversation with [peerId]. Returns null with [error] set on failure.
  Future<(ChatConversation?, String?)> start(int peerId) async {
    try {
      final data = _decode(await http.post(_uri('start.php'), headers: _headers, body: jsonEncode({'peer_id': peerId})));
      if (data['success'] == true) {
        return (ChatConversation.fromJson(Map<String, dynamic>.from(data['data']['conversation'])), null);
      }
      return (null, '${data['message'] ?? 'Could not open chat'}');
    } catch (e) {
      return (null, 'Network error. Check your connection.');
    }
  }

  /// Messages oldest-first. Use [afterId] to poll for new ones, [beforeId] to page older,
  /// [since] (a previous serverTime) to learn which messages were deleted for everyone.
  Future<ChatPage?> messages(int conversationId, {int? afterId, int? beforeId, String? since}) async {
    try {
      final data = _decode(await http.get(
        _uri('messages.php', {
          'conversation_id': '$conversationId',
          if (afterId != null) 'after_id': '$afterId',
          if (beforeId != null) 'before_id': '$beforeId',
          'since': ?since,
        }),
        headers: _headers,
      ));
      if (data['success'] != true) return null;
      final d = data['data'];
      return ChatPage(
        messages: (d['messages'] as List).map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e))).toList(),
        hasMore: d['has_more'] == true,
        deletedIds: ((d['deleted_ids'] as List?) ?? []).map((e) => int.tryParse('$e') ?? 0).toList(),
        serverTime: d['server_time'] as String?,
        blockedByMe: d['blocked_by_me'] == true,
        canSend: d['can_send'] != false,
        deleteWindow: Duration(seconds: int.tryParse('${d['delete_window_seconds'] ?? 0}') ?? 0),
        requestStatus: (d['request_status'] as String?)?.isNotEmpty == true ? d['request_status'] : 'accepted',
        requestedBy: d['requested_by'] == null ? null : int.tryParse('${d['requested_by']}'),
        isRequester: d['is_requester'] == true,
      );
    } catch (e) {
      debugPrint('chat messages error: $e');
      return null;
    }
  }

  /// Sends text and/or a photo (base64 JPG/PNG). Returns the saved message, or an error text.
  Future<(ChatMessage?, String?)> send(int conversationId, String body, {String? imageBase64}) async {
    try {
      final data = _decode(await http
          .post(
            _uri('send.php'),
            headers: _headers,
            body: jsonEncode({
              'conversation_id': conversationId,
              'body': body,
              'image_base64': ?imageBase64,
            }),
          )
          .timeout(const Duration(seconds: 90)));
      if (data['success'] != true) return (null, '${data['message'] ?? 'Could not send'}');
      return (ChatMessage.fromJson(Map<String, dynamic>.from(data['data']['message'])), null);
    } catch (e) {
      debugPrint('chat send error: $e');
      return (null, 'Network error. Tap to retry.');
    }
  }

  /// [everyone] = delete for both sides (sender only, within the time limit).
  Future<String?> deleteMessage(int messageId, {required bool everyone}) async {
    try {
      final data = _decode(await http.post(
        _uri('delete.php'),
        headers: _headers,
        body: jsonEncode({'message_id': messageId, 'scope': everyone ? 'everyone' : 'me'}),
      ));
      return data['success'] == true ? null : '${data['message'] ?? 'Could not delete'}';
    } catch (e) {
      return 'Network error. Try again.';
    }
  }

  /// Respond to a chat request with accept or decline.
  Future<(bool, String?)> respondRequest(int conversationId, {required bool accept}) async {
    try {
      final data = _decode(await http.post(
        _uri('respond_request.php'),
        headers: _headers,
        body: jsonEncode({
          'conversation_id': conversationId,
          'action': accept ? 'accept' : 'decline',
        }),
      ));
      if (data['success'] == true) {
        return (true, null);
      }
      return (false, '${data['message'] ?? 'Could not update request'}');
    } catch (e) {
      debugPrint('chat respondRequest error: $e');
      return (false, 'Network error. Try again.');
    }
  }

  Future<String?> setBlocked(int conversationId, bool blocked) async {
    try {
      final data = _decode(await http.post(
        _uri('block.php'),
        headers: _headers,
        body: jsonEncode({'conversation_id': conversationId, 'blocked': blocked}),
      ));
      return data['success'] == true ? null : '${data['message'] ?? 'Could not update'}';
    } catch (e) {
      return 'Network error. Try again.';
    }
  }
}
