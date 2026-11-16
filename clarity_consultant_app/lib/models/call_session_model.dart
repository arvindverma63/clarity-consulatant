class CallSessionModel {
  final int id;
  final String roomId;
  final int callerId;
  final int receiverId;
  final String callType; // 'video' or 'audio'
  final String status; // 'pending', 'ringing', 'accepted', 'rejected', 'ended', 'missed'
  final String? startTime;
  final String? endTime;
  final int durationSeconds;
  final double totalCost;
  final String? peerName;
  final String? peerAvatar;
  final String? peerTitle;
  final bool hasViolation;
  final int? violationOffenderId;
  final int? maxDurationSeconds;

  CallSessionModel({
    required this.id,
    required this.roomId,
    required this.callerId,
    required this.receiverId,
    required this.callType,
    required this.status,
    this.startTime,
    this.endTime,
    this.durationSeconds = 0,
    this.totalCost = 0.0,
    this.peerName,
    this.peerAvatar,
    this.peerTitle,
    this.hasViolation = false,
    this.violationOffenderId,
    this.maxDurationSeconds,
  });

  factory CallSessionModel.fromJson(Map<String, dynamic> json) {
    final vDetails = json['violation_details'] as Map<String, dynamic>?;
    return CallSessionModel(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      roomId: json['room_id']?.toString() ?? '',
      callerId: int.tryParse(json['caller_id']?.toString() ?? '0') ?? 0,
      receiverId: int.tryParse(json['receiver_id']?.toString() ?? '0') ?? 0,
      callType: json['call_type']?.toString() ?? 'video',
      status: json['status']?.toString() ?? 'pending',
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      durationSeconds: int.tryParse(json['duration_seconds']?.toString() ?? '0') ?? 0,
      totalCost: double.tryParse(json['total_cost']?.toString() ?? '0.0') ?? 0.0,
      peerName: json['peer_name']?.toString() ?? json['caller_name']?.toString() ?? json['receiver_name']?.toString(),
      peerAvatar: json['peer_avatar']?.toString() ?? json['caller_avatar']?.toString() ?? json['receiver_avatar']?.toString(),
      peerTitle: json['peer_title']?.toString() ?? json['caller_title']?.toString() ?? json['receiver_title']?.toString(),
      hasViolation: json['has_violation'] == true,
      violationOffenderId: vDetails != null ? int.tryParse(vDetails['offender_id']?.toString() ?? '') : null,
      maxDurationSeconds: int.tryParse(json['max_duration_seconds']?.toString() ?? ''),
    );
  }
}
