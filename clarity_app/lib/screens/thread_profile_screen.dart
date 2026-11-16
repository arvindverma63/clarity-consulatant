import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/posts_service.dart';
import '../widgets/thread_list.dart';
import '../widgets/ui.dart';
import 'thread_users_screen.dart';

/// A professional's public page: who they are, followers, a Follow button and their threads.
/// Opened from a thread, a comment, a notification or a people list.
class ThreadProfileScreen extends StatefulWidget {
  final int userId;

  /// Told when the viewer follows or unfollows, so the screen underneath can update.
  final ValueChanged<bool>? onFollowChanged;

  /// Set by the client app to open the consultant's booking page (call, message, reviews).
  /// Left null in the consultant app.
  static void Function(BuildContext context, int consultantId)? openConsultantPage;

  const ThreadProfileScreen({super.key, required this.userId, this.onFollowChanged});

  @override
  State<ThreadProfileScreen> createState() => _ThreadProfileScreenState();
}

class _ThreadProfileScreenState extends State<ThreadProfileScreen> {
  final _service = PostsService();
  final _listKey = GlobalKey<ThreadListState>();

  ThreadProfile? _profile;
  bool _failed = false;
  bool _followBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final profile = await _service.profile(widget.userId);
    if (!mounted) return;
    setState(() {
      _profile = profile ?? _profile;
      _failed = _profile == null;
    });
  }

  Future<void> _toggleFollow() async {
    final p = _profile;
    if (p == null || _followBusy) return;
    final follow = !p.isFollowing;
    setState(() {
      _followBusy = true;
      p.isFollowing = follow;
      p.followerCount += follow ? 1 : -1;
    });
    final count = await _service.setFollowing(p.id, follow);
    if (!mounted) return;
    setState(() {
      _followBusy = false;
      if (count == null) {
        p.isFollowing = !follow;
        p.followerCount += follow ? -1 : 1;
      } else {
        p.followerCount = count;
      }
    });
    if (count == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Could not update. Check your connection.'),
          backgroundColor: AppConstants.callHangup,
        ));
      return;
    }
    widget.onFollowChanged?.call(follow);
  }

  void _openPeople({required bool followers}) {
    final p = _profile!;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ThreadUsersScreen(
        title: followers ? 'Followers' : 'Following',
        emptyText: followers ? 'No followers yet.' : 'Not following anyone yet.',
        loader: () => followers ? _service.followers(p.id) : _service.following(p.id),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(title: Text(p?.name.isNotEmpty == true ? p!.name : 'Profile')),
      body: p == null
          ? (_failed
              ? EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load this profile',
                  message: 'Check your connection and try again.',
                  action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
                )
              : const Center(child: CircularProgressIndicator()))
          : ThreadList(
              key: _listKey,
              linkToAuthor: false,
              header: _header(p),
              loader: (beforeId, _) => _service.feed(beforeId: beforeId, consultantId: p.id),
              empty: EmptyState(
                icon: Icons.forum_outlined,
                title: 'No threads yet',
                message: p.isMe ? 'Your threads will appear here.' : '${p.name} hasn\'t posted a thread yet.',
              ),
            ),
    );
  }

  Widget _header(ThreadProfile p) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle = [?p.title, ?p.category].join(' · ');
    final openPage = ThreadProfileScreen.openConsultantPage;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: const BoxDecoration(
        color: AppConstants.surface,
        border: Border(bottom: BorderSide(color: AppConstants.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(name: p.name, url: p.avatar, size: 68, online: p.isOnline),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: textTheme.titleLarge),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          if (p.bio != null) ...[
            const SizedBox(height: 14),
            Text(p.bio!, style: const TextStyle(fontSize: 14, height: 1.45, color: AppConstants.textPrimary)),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              _Stat(value: p.postCount, label: p.postCount == 1 ? 'thread' : 'threads'),
              _Stat(
                value: p.followerCount,
                label: p.followerCount == 1 ? 'follower' : 'followers',
                onTap: () => _openPeople(followers: true),
              ),
              _Stat(value: p.followingCount, label: 'following', onTap: () => _openPeople(followers: false)),
            ],
          ),
          if (!p.isMe && p.isConsultant) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: p.isFollowing
                      ? OutlinedButton(onPressed: _followBusy ? null : _toggleFollow, child: const Text('Following'))
                      : FilledButton(onPressed: _followBusy ? null : _toggleFollow, child: const Text('Follow')),
                ),
                if (openPage != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => openPage(context, p.id),
                      child: const Text('Call or message'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;
  final VoidCallback? onTap;
  const _Stat({required this.value, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(label, style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}
