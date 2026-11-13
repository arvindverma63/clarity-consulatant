import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class CallHistoryScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const CallHistoryScreen({super.key, this.onOpenDrawer});

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  List<CallSessionModel> _history = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() => _isLoading = true);
    final calls = await ApiService().getCallHistory();
    if (mounted) {
      setState(() {
        _history = calls;
        _isLoading = false;
      });
    }
  }

  String _formatDuration(int seconds) {
    if (seconds <= 0) return '0s';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return mins > 0 ? '${mins}m ${secs}s' : '${secs}s';
  }

  (String, Color) _statusLabel(String status) {
    switch (status) {
      case 'ended':
        return ('Completed', AppConstants.success);
      case 'missed':
        return ('Missed', AppConstants.callHangup);
      case 'rejected':
        return ('Declined', AppConstants.callHangup);
      case 'accepted':
        return ('In progress', AppConstants.primary);
      default:
        return (status.isEmpty ? 'Unknown' : '${status[0].toUpperCase()}${status.substring(1)}', AppConstants.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('Call history'), actions: const [NotificationBell()]),
      body: RefreshIndicator(
        onRefresh: _fetchHistory,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _history.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      EmptyState(
                        icon: Icons.history_rounded,
                        title: 'No calls yet',
                        message: 'Your consultations will appear here.',
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.gutter),
                    itemCount: _history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final call = _history[index];
                      final isVideo = call.callType == 'video';
                      final (label, color) = _statusLabel(call.status);

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Row(
                            children: [
                              AppAvatar(name: call.peerName ?? '?', url: call.peerAvatar, size: 44),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      call.peerName ?? 'Consultation',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          isVideo ? Icons.videocam_outlined : Icons.call_outlined,
                                          size: 16,
                                          color: AppConstants.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(_formatDuration(call.durationSeconds), style: textTheme.bodySmall),
                                        const SizedBox(width: AppSpacing.sm),
                                        Tag(label, color: color),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (call.totalCost > 0)
                                Text(
                                  '${AppConstants.currencySymbol}${call.totalCost.toStringAsFixed(2)}',
                                  style: textTheme.titleSmall,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
