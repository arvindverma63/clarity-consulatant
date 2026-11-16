import 'package:flutter/material.dart';
import '../models/status_model.dart';
import '../services/status_service.dart';
import '../widgets/status_ring_avatar.dart';
import '../constants.dart';
import '../screens/status_story_view_screen.dart';

class StatusTray extends StatelessWidget {
  const StatusTray({super.key});

  static String _shortName(String full) {
    final parts = full.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '';
    return parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final statusService = StatusService();

    return ValueListenableBuilder<List<ConsultantStatusGroup>>(
      valueListenable: statusService.recentStatuses,
      builder: (context, recentGroups, _) {
        if (recentGroups.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.amp_stories_rounded, size: 18, color: Color(0xFF00A884)),
                  SizedBox(width: 6),
                  Text(
                    'Consultant Updates',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 98,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: recentGroups.length,
                itemBuilder: (context, index) {
                  final group = recentGroups[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => StatusStoryViewScreen(
                              statuses: group.statuses,
                              consultantId: group.consultantId,
                              consultantName: group.name,
                              consultantAvatar: group.avatar,
                              consultantTitle: group.title,
                              onFinished: () => statusService.loadStatuses(),
                            ),
                          ),
                        );
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusRingAvatar(
                            url: group.avatar,
                            name: group.name,
                            radius: 28,
                            statusCount: group.statuses.length,
                            hasUnseen: group.hasUnseen,
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: 64,
                            child: Text(
                              _shortName(group.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: group.hasUnseen ? FontWeight.w600 : FontWeight.normal,
                                color: group.hasUnseen ? AppConstants.textPrimary : AppConstants.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

