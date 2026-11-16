import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/posts_service.dart';
import '../widgets/ui.dart';
import 'thread_profile_screen.dart';

/// A list of people: who liked a thread, a professional's followers, or who someone follows.
/// Professionals can be followed from the list and opened.
class ThreadUsersScreen extends StatefulWidget {
  final String title;
  final String emptyText;
  final Future<List<ThreadUser>?> Function() loader;

  const ThreadUsersScreen({super.key, required this.title, required this.emptyText, required this.loader});

  @override
  State<ThreadUsersScreen> createState() => _ThreadUsersScreenState();
}

class _ThreadUsersScreenState extends State<ThreadUsersScreen> {
  List<ThreadUser>? _users;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final users = await widget.loader();
    if (!mounted) return;
    setState(() {
      _users = users ?? _users;
      _failed = _users == null;
    });
  }

  Future<void> _toggleFollow(ThreadUser user) async {
    final follow = !user.isFollowing;
    setState(() => user.isFollowing = follow);
    final count = await PostsService().setFollowing(user.id, follow);
    if (!mounted || count != null) return;
    setState(() => user.isFollowing = !follow);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('Could not update. Check your connection.'),
        backgroundColor: AppConstants.callHangup,
      ));
  }

  void _open(ThreadUser user) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ThreadProfileScreen(
        userId: user.id,
        onFollowChanged: (following) {
          if (mounted) setState(() => user.isFollowing = following);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final users = _users;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: Text(widget.title)),
      body: users == null
          ? (_failed
              ? EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load this list',
                  message: 'Check your connection and try again.',
                  action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
                )
              : const Center(child: CircularProgressIndicator()))
          : users.isEmpty
              ? EmptyState(icon: Icons.group_outlined, title: widget.emptyText)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: users.length,
                    itemBuilder: (context, i) => _tile(users[i]),
                  ),
                ),
    );
  }

  Widget _tile(ThreadUser user) {
    final name = user.name.trim().isEmpty ? 'User' : user.name.trim();
    return ListTile(
      key: ValueKey(user.id),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: AppAvatar(name: name, url: user.avatar, size: 44),
      title: Text(
        user.isMe ? '$name (you)' : name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        user.isConsultant ? (user.title ?? 'Consultant') : 'Client',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: user.isConsultant ? () => _open(user) : null,
      trailing: user.isConsultant && !user.isMe
          ? (user.isFollowing
              ? OutlinedButton(
                  onPressed: () => _toggleFollow(user),
                  style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: const Text('Following'),
                )
              : FilledButton(
                  onPressed: () => _toggleFollow(user),
                  style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: const Text('Follow'),
                ))
          : null,
    );
  }
}
