import 'package:flutter/material.dart';
import '../models/status_model.dart';
import '../services/status_service.dart';
import '../services/api_service.dart';
import '../widgets/status_ring_avatar.dart';
import '../constants.dart';
import '../screens/create_status_screen.dart';
import '../screens/status_story_view_screen.dart';
import '../screens/status_screen.dart';

class StatusTray extends StatelessWidget {
  final VoidCallback? onSeeAll;

  const StatusTray({super.key, this.onSeeAll});

  static String _shortName(String full) {
    final parts = full.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '';
    return parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;
    final statusService = StatusService();

    return ValueListenableBuilder<List<StatusItem>>(
      valueListenable: statusService.myStatuses,
      builder: (context, myStatuses, _) {
        return ValueListenableBuilder<List<ConsultantStatusGroup>>(
          valueListenable: statusService.recentStatuses,
          builder: (context, recentGroups, _) {
            final hasMyStatus = myStatuses.isNotEmpty;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.amp_stories_rounded, size: 18, color: Color(0xFF00A884)),
                          SizedBox(width: 6),
                          Text(
                            'Status Updates',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () {
                          if (onSeeAll != null) {
                            onSeeAll!();
                          } else {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const StatusScreen()),
                            );
                          }
                        },
                        child: const Text(
                          'View all',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF00A884),
                          ),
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
                    itemCount: 1 + recentGroups.length,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        // My Status
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: GestureDetector(
                            onTap: () {
                              if (hasMyStatus) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => StatusStoryViewScreen(
                                      statuses: myStatuses,
                                      consultantName: user?.name ?? 'My Status',
                                      consultantAvatar: user?.avatar,
                                      consultantTitle: user?.title,
                                      onFinished: () => statusService.loadStatuses(),
                                    ),
                                  ),
                                );
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const CreateStatusScreen(initialTextMode: false),
                                  ),
                                ).then((_) => statusService.loadStatuses());
                              }
                            },
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                StatusRingAvatar(
                                  url: user?.avatar,
                                  name: user?.name ?? 'You',
                                  radius: 28,
                                  statusCount: myStatuses.length,
                                  hasUnseen: true,
                                  showAddBadge: !hasMyStatus,
                                  onAddTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const CreateStatusScreen(initialTextMode: false),
                                      ),
                                    ).then((_) => statusService.loadStatuses());
                                  },
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  width: 64,
                                  child: Text(
                                    hasMyStatus ? 'My status' : 'Add status',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: hasMyStatus ? FontWeight.w600 : FontWeight.normal,
                                      color: hasMyStatus ? const Color(0xFF00A884) : AppConstants.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final group = recentGroups[index - 1];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => StatusStoryViewScreen(
                                  statuses: group.statuses,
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
      },
    );
  }
}

