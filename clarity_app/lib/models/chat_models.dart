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
  final bool blockedByMe;
  final String requestStatus; // 'none', 'pending', 'accepted', 'declined'
  final int? requestedBy;
  final bool isRequester;

  const ChatConversation({
    required this.id,
    required this.peer,
    this.lastMessage,
    this.lastSenderId,
    this.lastMessageAt,
    this.unread = 0,
    this.blockedByMe = false,
    this.requestStatus = 'accepted',
    this.requestedBy,
    this.isRequester = false,
  });

  bool get isPending => requestStatus == 'pending';
  bool get isAccepted => requestStatus == 'accepted';
  bool get isDeclined => requestStatus == 'declined';
  bool get isNone => requestStatus == 'none';

  factory ChatConversation.fromJson(Map<String, dynamic> j) => ChatConversation(
        id: int.tryParse('${j['id']}') ?? 0,
        peer: ChatPeer.fromJson(Map<String, dynamic>.from(j['peer'] ?? {})),
        lastMessage: j['last_message'] as String?,
        lastSenderId: j['last_sender_id'] == null ? null : int.tryParse('${j['last_sender_id']}'),
        lastMessageAt: _parseUtc(j['last_message_at']),
        unread: int.tryParse('${j['unread'] ?? 0}') ?? 0,
        blockedByMe: j['blocked_by_me'] == true,
        requestStatus: (j['request_status'] as String?)?.isNotEmpty == true ? j['request_status'] : 'accepted',
        requestedBy: j['requested_by'] == null ? null : int.tryParse('${j['requested_by']}'),
        isRequester: j['is_requester'] == true,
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
  final String? imageUrl;
  final int? imageWidth;
  final int? imageHeight;
  final bool deleted; // deleted for everyone
  final String? localImagePath; // photo being uploaded from this phone
  final String? pendingImageBase64; // kept so a failed photo can be retried

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.status = ChatMessageStatus.sent,
    this.imageUrl,
    this.imageWidth,
    this.imageHeight,
    this.deleted = false,
    this.localImagePath,
    this.pendingImageBase64,
  });

  bool get hasImage => imageUrl != null || localImagePath != null;

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: int.tryParse('${j['id']}') ?? 0,
        conversationId: int.tryParse('${j['conversation_id']}') ?? 0,
        senderId: int.tryParse('${j['sender_id']}') ?? 0,
        body: '${j['body'] ?? ''}',
        createdAt: _parseUtc(j['created_at']) ?? DateTime.now(),
        imageUrl: (j['image_url'] as String?)?.isNotEmpty == true ? j['image_url'] : null,
        imageWidth: j['image_w'] == null ? null : int.tryParse('${j['image_w']}'),
        imageHeight: j['image_h'] == null ? null : int.tryParse('${j['image_h']}'),
        deleted: j['deleted'] == true,
      );

  ChatMessage copyWith({int? id, DateTime? createdAt, ChatMessageStatus? status}) => ChatMessage(
        id: id ?? this.id,
        conversationId: conversationId,
        senderId: senderId,
        body: body,
        createdAt: createdAt ?? this.createdAt,
        status: status ?? this.status,
        imageUrl: imageUrl,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        deleted: deleted,
        localImagePath: localImagePath,
        pendingImageBase64: pendingImageBase64,
      );

  /// Same message shown as "This message was deleted".
  ChatMessage asDeleted() => ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        body: '',
        createdAt: createdAt,
        deleted: true,
      );
}

/// Result of loading/polling messages.
class ChatPage {
  final List<ChatMessage> messages;
  final bool hasMore;
  final List<int> deletedIds;
  final String? serverTime;
  final bool blockedByMe;
  final bool canSend;
  final Duration deleteWindow;
  final String requestStatus;
  final int? requestedBy;
  final bool isRequester;

  const ChatPage({
    required this.messages,
    required this.hasMore,
    required this.deletedIds,
    required this.serverTime,
    required this.blockedByMe,
    required this.canSend,
    required this.deleteWindow,
    this.requestStatus = 'accepted',
    this.requestedBy,
    this.isRequester = false,
  });
}

DateTime? _parseUtc(dynamic v) {
  if (v == null || '$v'.isEmpty) return null;
  return DateTime.tryParse('$v')?.toLocal();
}
