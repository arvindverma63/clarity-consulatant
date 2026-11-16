import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'consultant_detail_screen.dart';
import 'video_call_screen.dart';
import 'chat_screen.dart';
import '../services/chat_service.dart';

/// Directory of all consultants (clients are not listed in the client app).
class UsersScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const UsersScreen({super.key, this.onOpenDrawer});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _searchController = TextEditingController();
  List<UserModel> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    final users = await ApiService().getUsers(role: 'consultant', search: _searchController.text.trim());
    if (!mounted) return;
    setState(() {
      _users = users;
      _isLoading = false;
    });
  }

  Future<void> _callUser(UserModel user) async {
    final callSession = await ApiService().initiateCall(receiverId: user.id, callType: 'video');
    if (!mounted) return;

    if (callSession != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: callSession.roomId,
            receiverId: user.id,
            isCaller: true,
            peerName: user.name,
            peerAvatar: user.avatar,
            callType: 'video',
            maxDurationSeconds: callSession.maxDurationSeconds,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not call ${user.name}. They may be unavailable.'),
        backgroundColor: AppConstants.callHangup,
      ));
    }
  }

  Future<void> _openChat(UserModel user) async {
    final (conv, error) = await ChatService().start(user.id);
    if (!mounted) return;
    if (conv == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error ?? 'Could not open chat with ${user.name}'),
        backgroundColor: AppConstants.callHangup,
      ));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatScreen(conversationId: conv.id, peer: conv.peer)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('All consultants'), actions: const [NotificationBell()]),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, AppSpacing.sm),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _fetchUsers(),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by name or expertise',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _fetchUsers();
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchUsers,
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _users.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 60),
                            EmptyState(
                              icon: Icons.people_outline_rounded,
                              title: 'No consultants found',
                              message: 'Try a different search.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xl),
                          itemCount: _users.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, i) {
                            final user = _users[i];
                            return Card(
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => ConsultantDetailScreen(consultantId: user.id)),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.lg),
                                  child: Row(
                                    children: [
                                      AppAvatar(name: user.name, url: user.avatar, size: 48, online: user.isOnline),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(user.name,
                                                maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall),
                                            const SizedBox(height: 2),
                                            Text(
                                              [
                                                if (user.title?.isNotEmpty == true) user.title!,
                                                if (user.category?.isNotEmpty == true) user.category!,
                                              ].join('  ·  '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      IconButton.filledTonal(
                                        onPressed: () => _openChat(user),
                                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                                        tooltip: 'Chat',
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      IconButton.filled(
                                        onPressed: () => _callUser(user),
                                        icon: const Icon(Icons.videocam_rounded, size: 20),
                                        tooltip: 'Video call',
                                        style: IconButton.styleFrom(backgroundColor: AppConstants.primary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
