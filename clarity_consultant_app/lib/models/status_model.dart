import 'package:flutter/material.dart';

class StatusViewer {
  final int viewerId;
  final String name;
  final String? avatar;
  final String role;
  final String? title;
  final String? viewedAt;
  final String timeAgo;

  StatusViewer({
    required this.viewerId,
    required this.name,
    this.avatar,
    required this.role,
    this.title,
    this.viewedAt,
    required this.timeAgo,
  });

  factory StatusViewer.fromJson(Map<String, dynamic> json) {
    return StatusViewer(
      viewerId: (json['viewer_id'] as num?)?.toInt() ?? 0,
      name: json['name'] ?? 'Viewer',
      avatar: json['avatar'],
      role: json['role'] ?? 'client',
      title: json['title'],
      viewedAt: json['viewed_at'],
      timeAgo: json['time_ago'] ?? '',
    );
  }
}

class StatusItem {
  final int id;
  final int consultantId;
  final String mediaType; // 'image' or 'text'
  final String? mediaUrl;
  final String caption;
  final String bgColor;
  final String fontStyle;
  final int viewsCount;
  final bool hasViewed;
  final String? createdAt;
  final String? expiresAt;
  final String timeAgo;
  final bool isMine;
  final String? consultantName;
  final String? consultantAvatar;
  final String? consultantTitle;
  final bool consultantIsOnline;
  final List<StatusViewer> recentViewers;

  StatusItem({
    required this.id,
    required this.consultantId,
    required this.mediaType,
    this.mediaUrl,
    required this.caption,
    required this.bgColor,
    required this.fontStyle,
    required this.viewsCount,
    required this.hasViewed,
    this.createdAt,
    this.expiresAt,
    required this.timeAgo,
    required this.isMine,
    this.consultantName,
    this.consultantAvatar,
    this.consultantTitle,
    this.consultantIsOnline = false,
    this.recentViewers = const [],
  });

  Color get parsedBgColor {
    try {
      final hex = bgColor.replaceAll('#', '');
      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      } else if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}
    return const Color(0xFF075E54);
  }

  factory StatusItem.fromJson(Map<String, dynamic> json) {
    List<StatusViewer> viewers = [];
    if (json['recent_viewers'] is List) {
      viewers = (json['recent_viewers'] as List)
          .map((v) => StatusViewer.fromJson(v as Map<String, dynamic>))
          .toList();
    }

    return StatusItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      consultantId: (json['consultant_id'] as num?)?.toInt() ?? 0,
      mediaType: json['media_type'] ?? 'image',
      mediaUrl: json['media_url'],
      caption: json['caption'] ?? '',
      bgColor: json['bg_color'] ?? '#075E54',
      fontStyle: json['font_style'] ?? 'default',
      viewsCount: (json['views_count'] as num?)?.toInt() ?? 0,
      hasViewed: json['has_viewed'] == true || json['has_viewed'] == 1,
      createdAt: json['created_at'],
      expiresAt: json['expires_at'],
      timeAgo: json['time_ago'] ?? '',
      isMine: json['is_mine'] == true,
      consultantName: json['consultant_name'],
      consultantAvatar: json['consultant_avatar'],
      consultantTitle: json['consultant_title'],
      consultantIsOnline: json['consultant_is_online'] == true,
      recentViewers: viewers,
    );
  }
}

class ConsultantStatusGroup {
  final int consultantId;
  final String name;
  final String? avatar;
  final String? title;
  final bool isOnline;
  final bool hasUnseen;
  final String? latestCreatedAt;
  final List<StatusItem> statuses;

  ConsultantStatusGroup({
    required this.consultantId,
    required this.name,
    this.avatar,
    this.title,
    this.isOnline = false,
    required this.hasUnseen,
    this.latestCreatedAt,
    required this.statuses,
  });

  factory ConsultantStatusGroup.fromJson(Map<String, dynamic> json) {
    final c = json['consultant'] as Map<String, dynamic>? ?? {};
    final statusList = (json['statuses'] as List? ?? [])
        .map((s) => StatusItem.fromJson(s as Map<String, dynamic>))
        .toList();

    return ConsultantStatusGroup(
      consultantId: (c['id'] as num?)?.toInt() ?? 0,
      name: c['name'] ?? 'Consultant',
      avatar: c['avatar'],
      title: c['title'],
      isOnline: c['is_online'] == true,
      hasUnseen: json['has_unseen'] == true,
      latestCreatedAt: json['latest_created_at'],
      statuses: statusList,
    );
  }
}

