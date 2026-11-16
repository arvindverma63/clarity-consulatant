import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';

/// Round avatar with initial fallback and optional online dot (used by chat screens).
class ChatAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final bool online;

  const ChatAvatar({super.key, required this.name, this.url, this.size = 48, this.online = false});

  @override
  Widget build(BuildContext context) {
    final initial = Container(
      color: AppConstants.primarySoft,
      alignment: Alignment.center,
      child: Text(
        name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?',
        style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w600, color: AppConstants.primaryLight),
      ),
    );
    final dot = size * 0.28;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child: SizedBox.expand(
              child: url != null && url!.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: url!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(color: AppConstants.divider),
                      errorWidget: (_, _, _) => initial,
                    )
                  : initial,
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: AppConstants.callOnline,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppConstants.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
