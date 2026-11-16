import 'package:flutter/material.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import 'chat_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'video_call_screen.dart';
import 'wallet_screen.dart';
import 'login_screen.dart';

class ConsultantDetailScreen extends StatefulWidget {
  final int consultantId;

  const ConsultantDetailScreen({super.key, required this.consultantId});

  @override
  State<ConsultantDetailScreen> createState() => _ConsultantDetailScreenState();
}

class _ConsultantDetailScreenState extends State<ConsultantDetailScreen> {
  Map<String, dynamic>? _data;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() => _isLoading = true);
    final detail = await ApiService().getConsultantDetail(widget.consultantId);
    if (mounted) {
      setState(() {
        _data = detail;
        _isLoading = false;
      });
    }
  }

  Future<void> _startCall(String callType) async {
    if (_data == null) return;

    final currentUser = ApiService().currentUser;
    if (currentUser?.isGuest == true) {
      final res = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Guest Account'),
          content: const Text(
            'Guest accounts cannot place calls without adding minutes. Please sign in or add minutes to your wallet.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: const Text('Cancel')),
            OutlinedButton(onPressed: () => Navigator.pop(ctx, 'signin'), child: const Text('Sign in')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'wallet'), child: const Text('Add minutes')),
          ],
        ),
      );
      if (!mounted) return;
      if (res == 'signin') {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      } else if (res == 'wallet') {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen()));
      }
      return;
    }

    final wallet = await ApiService().getWalletDetails();
    if (!mounted) return;
    final mins = (wallet?['available_minutes'] as num?)?.toInt() ?? 0;
    if (mins <= 0) {
      final buyMore = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Add minutes to call'),
          content: const Text(
            'You have no consultation minutes left. Add minutes to your wallet to start a consultation.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add minutes')),
          ],
        ),
      );
      if (buyMore == true && mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen()));
      }
      return;
    }

    final session = await ApiService().initiateCall(receiverId: widget.consultantId, callType: callType);
    if (!mounted) return;

    if (session != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: session.roomId,
            receiverId: widget.consultantId,
            peerName: _data!['name'] ?? 'Consultant',
            peerAvatar: _data!['avatar'],
            isCaller: true,
            callType: callType,
          ),
        ),
      );
    } else {
      final err = ApiService().lastCallError ?? 'Could not start the call. Check your connection and try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err),
        backgroundColor: AppConstants.callHangup,
      ));
    }
  }

  bool _openingChat = false;

  Future<void> _openChat() async {
    if (_openingChat) return;
    setState(() => _openingChat = true);
    final (conv, error) = await ChatService().start(widget.consultantId);
    if (!mounted) return;
    setState(() => _openingChat = false);
    if (conv == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error ?? 'Could not open chat'),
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
    if (_isLoading) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }

    if (_data == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Consultant')),
        body: EmptyState(
          icon: Icons.cloud_off_rounded,
          title: 'Could not load this profile',
          message: 'Check your connection and try again.',
          action: OutlinedButton(onPressed: _loadDetail, child: const Text('Retry')),
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final d = _data!;
    final name = '${d['name'] ?? ''}';
    final title = '${d['title'] ?? ''}';
    final category = '${d['category'] ?? ''}';
    final bio = '${d['bio'] ?? ''}'.trim();
    final hourlyRate = double.tryParse('${d['hourly_rate']}') ?? 0;
    final rating = double.tryParse('${d['rating']}') ?? 0;
    final reviewsCount = int.tryParse('${d['reviews_count']}') ?? 0;
    final isOnline = d['is_online'] == 1 || d['is_online'] == '1' || d['is_online'] == true;
    final reviews = (d['reviews'] as List?) ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text('Consultant')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          // Header
          Row(
            children: [
              AppAvatar(name: name, url: d['avatar'], size: 80, online: isOnline),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(child: Text(name, style: textTheme.titleLarge)),
                        const SizedBox(width: 4),
                        const Icon(Icons.verified_rounded, size: 18, color: AppConstants.primary),
                      ],
                    ),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(title, style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary)),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        if (category.isNotEmpty) ...[Tag(category), const SizedBox(width: AppSpacing.sm)],
                        Text(
                          isOnline ? 'Available now' : 'Currently away',
                          style: textTheme.bodySmall?.copyWith(
                            color: isOnline ? AppConstants.success : AppConstants.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),

          // Stats
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    _Stat(value: rating > 0 ? rating.toStringAsFixed(1) : '—', label: 'Rating'),
                    const VerticalDivider(),
                    _Stat(value: '$reviewsCount', label: 'Reviews'),
                    const VerticalDivider(),
                    _Stat(value: '${AppConstants.currencySymbol}${hourlyRate.toStringAsFixed(0)}', label: 'Per hour'),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader('About'),
          Text(
            bio.isNotEmpty ? bio : 'This consultant has not added a bio yet.',
            style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary, height: 1.6),
          ),
          const SizedBox(height: AppSpacing.xl),

          SectionHeader(
            'Reviews',
            trailing: reviews.isNotEmpty ? Text('${reviews.length}', style: textTheme.bodySmall) : null,
          ),
          if (reviews.isEmpty)
            Text('No reviews yet.', style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary))
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < reviews.length; i++) ...[
                    if (i > 0) const Divider(),
                    _ReviewTile(review: reviews[i]),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppConstants.surface,
          border: Border(top: BorderSide(color: AppConstants.divider)),
        ),
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.md),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              IconButton.outlined(
                onPressed: _openingChat ? null : _openChat,
                tooltip: 'Message',
                style: IconButton.styleFrom(
                  fixedSize: const Size(48, 48),
                  side: const BorderSide(color: AppConstants.border),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                ),
                icon: _openingChat
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.chat_bubble_outline_rounded, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                onPressed: () => _startCall('audio'),
                tooltip: 'Audio call',
                style: IconButton.styleFrom(
                  fixedSize: const Size(48, 48),
                  side: const BorderSide(color: AppConstants.border),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                ),
                icon: const Icon(Icons.call_outlined, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _startCall('video'),
                  icon: const Icon(Icons.videocam_rounded, size: 20),
                  label: const Text('Video call'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(value, style: textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(label, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final dynamic review;
  const _ReviewTile({required this.review});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stars = int.tryParse('${review['rating']}') ?? 0;
    final comment = '${review['comment'] ?? ''}'.trim();
    final name = '${review['client_name'] ?? 'Client'}';

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(name: name, url: review['client_avatar'], size: 32),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(name, style: textTheme.titleSmall)),
              for (var i = 0; i < 5; i++)
                Icon(
                  Icons.star_rounded,
                  size: 16,
                  color: i < stars ? AppConstants.accent : AppConstants.border,
                ),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(comment, style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary, height: 1.5)),
          ],
        ],
      ),
    );
  }
}
