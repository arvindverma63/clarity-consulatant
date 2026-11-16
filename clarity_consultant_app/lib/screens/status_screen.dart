import 'package:flutter/material.dart';
import '../models/status_model.dart';
import '../services/status_service.dart';
import '../services/api_service.dart';
import '../widgets/status_ring_avatar.dart';
import '../widgets/ui.dart';
import '../constants.dart';
import 'create_status_screen.dart';
import 'status_story_view_screen.dart';

class StatusScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const StatusScreen({super.key, this.onOpenDrawer});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  final StatusService _statusService = StatusService();

  @override
  void initState() {
    super.initState();
    _statusService.loadStatuses();
  }

  void _openCreateStatus({bool textMode = false}) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateStatusScreen(initialTextMode: textMode),
      ),
    );
    if (updated == true) {
      _statusService.loadStatuses();
    }
  }

  void _openMyStatus() {
    final myStatuses = _statusService.myStatuses.value;
    if (myStatuses.isEmpty) {
      _openCreateStatus(textMode: false);
      return;
    }

    final user = ApiService().currentUser;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StatusStoryViewScreen(
          statuses: myStatuses,
          consultantName: user?.name ?? 'My Status',
          consultantAvatar: user?.avatar,
          consultantTitle: user?.title,
          onFinished: () => _statusService.loadStatuses(),
        ),
      ),
    ).then((_) => _statusService.loadStatuses());
  }

  void _openConsultantStatus(ConsultantStatusGroup group) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StatusStoryViewScreen(
          statuses: group.statuses,
          consultantName: group.name,
          consultantAvatar: group.avatar,
          consultantTitle: group.title,
          onFinished: () => _statusService.loadStatuses(),
        ),
      ),
    ).then((_) => _statusService.loadStatuses());
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;

    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        leading: drawerButton(widget.onOpenDrawer),
        title: const Text('Status'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => _statusService.loadStatuses(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _statusService.loadStatuses(),
        child: ValueListenableBuilder<bool>(
          valueListenable: _statusService.isLoading,
          builder: (context, loading, _) {
            return ValueListenableBuilder<List<StatusItem>>(
              valueListenable: _statusService.myStatuses,
              builder: (context, myStatuses, _) {
                return ValueListenableBuilder<List<ConsultantStatusGroup>>(
                  valueListenable: _statusService.recentStatuses,
                  builder: (context, recentGroups, _) {
                    final unseenGroups = recentGroups.where((g) => g.hasUnseen).toList();
                    final viewedGroups = recentGroups.where((g) => !g.hasUnseen).toList();

                    return ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: [
                        // 24-hour expiration notice
                        Container(
                          margin: const EdgeInsets.all(12),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppConstants.primarySoft.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppConstants.primaryDark),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.history_toggle_off_rounded, color: AppConstants.primaryLight, size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Status updates disappear automatically after 24 hours.',
                                  style: TextStyle(
                                    color: AppConstants.primaryLight,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Section 1: My Status
                        _buildMyStatusTile(user?.name ?? 'My Status', user?.avatar, myStatuses),

                        const Divider(height: 16, thickness: 1),

                        // Section 2: Recent Updates
                        if (unseenGroups.isNotEmpty) ...[
                          _sectionHeader('Recent updates'),
                          ...unseenGroups.map((g) => _buildStatusGroupTile(g, isUnseen: true)),
                          const Divider(height: 16, thickness: 1),
                        ],

                        // Section 3: Viewed Updates
                        if (viewedGroups.isNotEmpty) ...[
                          _sectionHeader('Viewed updates'),
                          ...viewedGroups.map((g) => _buildStatusGroupTile(g, isUnseen: false)),
                        ],

                        if (myStatuses.isEmpty && recentGroups.isEmpty && !loading)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                            alignment: Alignment.center,
                            child: Column(
                              children: [
                                Icon(Icons.amp_stories_outlined, size: 56, color: AppConstants.textMuted),
                                const SizedBox(height: 12),
                                const Text(
                                  'No active status updates',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Be the first to share an update with your clients and network!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppConstants.textSecondary, fontSize: 13),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00A884)),
                                  onPressed: () => _openCreateStatus(textMode: false),
                                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                                  label: const Text('Add status'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Small Pencil FAB for Text Status
          FloatingActionButton.small(
            heroTag: 'text_status_fab',
            backgroundColor: AppConstants.surface,
            elevation: 3,
            onPressed: () => _openCreateStatus(textMode: true),
            child: const Icon(Icons.edit_rounded, color: AppConstants.textPrimary, size: 20),
          ),
          const SizedBox(height: 12),
          // Large Camera FAB for Photo Status
          FloatingActionButton(
            heroTag: 'photo_status_fab',
            backgroundColor: const Color(0xFF00A884),
            elevation: 4,
            onPressed: () => _openCreateStatus(textMode: false),
            child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: AppConstants.textSecondary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildMyStatusTile(String name, String? avatar, List<StatusItem> myStatuses) {
    final hasStatus = myStatuses.isNotEmpty;
    final latestStatus = hasStatus ? myStatuses.last : null;

    String subtitle = 'Tap to add status update';
    if (hasStatus && latestStatus != null) {
      final totalViews = myStatuses.fold<int>(0, (sum, s) => sum + s.viewsCount);
      subtitle = '${latestStatus.timeAgo} • $totalViews view${totalViews == 1 ? '' : 's'}';
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: StatusRingAvatar(
        url: avatar,
        name: name,
        radius: 26,
        statusCount: myStatuses.length,
        hasUnseen: true,
        showAddBadge: !hasStatus,
        onAddTap: () => _openCreateStatus(textMode: false),
      ),
      title: const Text('My status', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: hasStatus ? const Color(0xFF00A884) : AppConstants.textSecondary,
          fontSize: 13,
          fontWeight: hasStatus ? FontWeight.w500 : FontWeight.normal,
        ),
      ),
      trailing: hasStatus
          ? IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF00A884), size: 26),
              tooltip: 'Add another status',
              onPressed: () => _openCreateStatus(textMode: false),
            )
          : null,
      onTap: _openMyStatus,
    );
  }

  Widget _buildStatusGroupTile(ConsultantStatusGroup group, {required bool isUnseen}) {
    final latest = group.statuses.isNotEmpty ? group.statuses.last : null;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: StatusRingAvatar(
        url: group.avatar,
        name: group.name,
        radius: 26,
        statusCount: group.statuses.length,
        hasUnseen: isUnseen,
      ),
      title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
      subtitle: Text(
        latest != null ? latest.timeAgo : 'Recently',
        style: const TextStyle(color: AppConstants.textSecondary, fontSize: 13),
      ),
      onTap: () => _openConsultantStatus(group),
    );
  }
}
