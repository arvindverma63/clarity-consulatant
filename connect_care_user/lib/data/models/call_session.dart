class CallSession {
  const CallSession({
    required this.sessionId,
    required this.roomId,
    required this.callerId,
    required this.receiverId,
    required this.callType,
    required this.status,
    this.peerName,
    this.peerAvatar,
  });

  final int sessionId;
  final String roomId;
  final int callerId;
  final int receiverId;
  final String callType;
  final String status;
  final String? peerName;
  final String? peerAvatar;

  factory CallSession.fromJson(Map<String, dynamic> json) {
    final receiver = json['receiver'];
    return CallSession(
      sessionId: (json['session_id'] as num?)?.toInt() ??
          (json['id'] as num?)?.toInt() ?? 0,
      roomId: json['room_id']?.toString() ?? '',
      callerId: (json['caller_id'] as num?)?.toInt() ?? 0,
      receiverId: (json['receiver_id'] as num?)?.toInt() ?? 0,
      callType: json['call_type']?.toString() ?? 'video',
      status: json['status']?.toString() ?? 'unknown',
      peerName: receiver is Map<String, dynamic>
          ? receiver['name']?.toString()
          : json['caller_name']?.toString() ??
              json['receiver_name']?.toString() ??
              json['peer_name']?.toString(),
      peerAvatar: receiver is Map<String, dynamic>
          ? receiver['avatar']?.toString()
          : json['caller_avatar']?.toString() ??
              json['receiver_avatar']?.toString() ??
              json['peer_avatar']?.toString(),
    );
  }
}

class CallSignal {
  const CallSignal({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.type,
    required this.payload,
  });

  final int id;
  final int senderId;
  final int receiverId;
  final String type;
  final Map<String, dynamic> payload;

  factory CallSignal.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    return CallSignal(
      id: (json['id'] as num?)?.toInt() ?? 0,
      senderId: (json['sender_id'] as num?)?.toInt() ?? 0,
      receiverId: (json['receiver_id'] as num?)?.toInt() ?? 0,
      type: json['type']?.toString() ?? '',
      payload: rawPayload is Map<String, dynamic>
          ? rawPayload
          : <String, dynamic>{},
    );
  }
}
