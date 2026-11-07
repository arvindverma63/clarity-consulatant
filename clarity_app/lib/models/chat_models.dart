/// Chat data models. Messages live in our MySQL database (not Firebase).
class ChatPeer {
  final int id;
  final String name;
  final String? avatar;
  final String? title;
  final String role;
  final bool isOnline;

  const ChatPeer({
    required this.id,
    required this.name,
    this.avatar,
    this.title,
    this.role = '',
    this.isOnline = false,
  });

  factory ChatPeer.fromJson(Map<String, dynamic> j) => ChatPeer(
        id: int.tryParse('${j['id']}') ?? 0,
        name: '${j['name'] ?? ''}',
        avatar: (j['avatar'] as String?)?.isNotEmpty == true ? j['avatar'] : null,
        title: j['title'] as String?,
        role: '${j['role'] ?? ''}',
        isOnline: j['is_online'] == 1 || j['is_online'] == '1' || j['is_online'] == true,
      );
}

class ChatConversation {
  final int id;
  final ChatPeer peer;
  final String? lastMessage;
  final int? lastSenderId;
  final DateTime? lastMessageAt;
  final int unread;

  const ChatConversation({
    required this.id,
    required this.peer,
    this.lastMessage,
    this.lastSenderId,
    this.lastMessageAt,
    this.unread = 0,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> j) => ChatConversation(
        id: int.tryParse('${j['id']}') ?? 0,
        peer: ChatPeer.fromJson(Map<String, dynamic>.from(j['peer'] ?? {})),
        lastMessage: j['last_message'] as String?,
        lastSenderId: j['last_sender_id'] == null ? null : int.tryParse('${j['last_sender_id']}'),
        lastMessageAt: _parseUtc(j['last_message_at']),
        unread: int.tryParse('${j['unread'] ?? 0}') ?? 0,
      );
}

enum ChatMessageStatus { sending, sent, failed }

class ChatMessage {
  final int id; // negative for messages not yet saved on the server
  final int conversationId;
  final int senderId;
  final String body;
  final DateTime createdAt;
  final ChatMessageStatus status;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.status = ChatMessageStatus.sent,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: int.tryParse('${j['id']}') ?? 0,
        conversationId: int.tryParse('${j['conversation_id']}') ?? 0,
        senderId: int.tryParse('${j['sender_id']}') ?? 0,
        body: '${j['body'] ?? ''}',
        createdAt: _parseUtc(j['created_at']) ?? DateTime.now(),
      );

  ChatMessage copyWith({int? id, DateTime? createdAt, ChatMessageStatus? status}) => ChatMessage(
        id: id ?? this.id,
        conversationId: conversationId,
        senderId: senderId,
        body: body,
        createdAt: createdAt ?? this.createdAt,
        status: status ?? this.status,
      );
}

DateTime? _parseUtc(dynamic v) {
  if (v == null || '$v'.isEmpty) return null;
  return DateTime.tryParse('$v')?.toLocal();
}
