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

  /// Messages oldest-first. Use [afterId] to poll for new ones, [beforeId] to page older.
  Future<({List<ChatMessage> messages, bool hasMore})?> messages(int conversationId, {int? afterId, int? beforeId}) async {
    try {
      final data = _decode(await http.get(
        _uri('messages.php', {
          'conversation_id': '$conversationId',
          if (afterId != null) 'after_id': '$afterId',
          if (beforeId != null) 'before_id': '$beforeId',
        }),
        headers: _headers,
      ));
      if (data['success'] != true) return null;
      final list = (data['data']['messages'] as List)
          .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (messages: list, hasMore: data['data']['has_more'] == true);
    } catch (e) {
      debugPrint('chat messages error: $e');
      return null;
    }
  }

  Future<ChatMessage?> send(int conversationId, String body) async {
    try {
      final data = _decode(await http.post(
        _uri('send.php'),
        headers: _headers,
        body: jsonEncode({'conversation_id': conversationId, 'body': body}),
      ));
      if (data['success'] != true) return null;
      return ChatMessage.fromJson(Map<String, dynamic>.from(data['data']['message']));
    } catch (e) {
      debugPrint('chat send error: $e');
      return null;
    }
  }
}
