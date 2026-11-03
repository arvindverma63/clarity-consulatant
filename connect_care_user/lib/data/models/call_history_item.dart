class CallHistoryItem {
  const CallHistoryItem({
    required this.id,
    required this.roomId,
    required this.callType,
    required this.status,
    required this.peerName,
    required this.peerTitle,
    required this.durationSeconds,
    required this.totalCost,
    this.createdAt,
  });

  final int id;
  final String roomId;
  final String callType;
  final String status;
  final String peerName;
  final String peerTitle;
  final int durationSeconds;
  final double totalCost;
  final DateTime? createdAt;

  factory CallHistoryItem.fromJson(Map<String, dynamic> json) {
    return CallHistoryItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      roomId: json['room_id']?.toString() ?? '',
      callType: json['call_type']?.toString() ?? 'video',
      status: json['status']?.toString() ?? 'unknown',
      peerName: json['peer_name']?.toString() ?? 'Consultant',
      peerTitle: json['peer_title']?.toString() ?? '',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      totalCost: (json['total_cost'] as num?)?.toDouble() ?? 0,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}
