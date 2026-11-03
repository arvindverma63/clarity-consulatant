import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';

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
    final remainingSecs = seconds % 60;
    if (mins > 0) {
      return '${mins}m ${remainingSecs}s';
    }
    return '${remainingSecs}s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        title: const Text('Consultation Logs', style: TextStyle(fontWeight: FontWeight.bold, color: AppConstants.textPrimary)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded, color: AppConstants.textPrimary, size: 26),
                tooltip: 'Navigation Menu',
                onPressed: widget.onOpenDrawer,
              )
            : null,
      ),
      body: RefreshIndicator(
        color: AppConstants.primary,
        onRefresh: _fetchHistory,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppConstants.primary))
            : _history.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.history_toggle_off_rounded, size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        const Text(
                          'No consultation records found',
                          style: TextStyle(fontSize: 16, color: AppConstants.textSecondary, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _history.length,
                    separatorBuilder: (context, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final call = _history[index];
                      final isVideo = call.callType == 'video';

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundImage: call.peerAvatar != null
                                  ? NetworkImage(call.peerAvatar!)
                                  : null,
                              child: call.peerAvatar == null
                                  ? const Icon(Icons.person)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    call.peerName ?? 'Consultation',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: AppConstants.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    call.peerTitle ?? 'Expert Consultation',
                                    style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        isVideo ? Icons.videocam_outlined : Icons.call_outlined,
                                        size: 14,
                                        color: AppConstants.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatDuration(call.durationSeconds),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppConstants.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: call.status == 'ended'
                                              ? Colors.green.shade50
                                              : Colors.red.shade50,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          call.status.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: call.status == 'ended'
                                                ? Colors.green.shade700
                                                : Colors.red.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (call.totalCost > 0)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '\$${call.totalCost.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppConstants.textPrimary,
                                    ),
                                  ),
                                  const Text(
                                    'Billed',
                                    style: TextStyle(fontSize: 11, color: AppConstants.textSecondary),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
