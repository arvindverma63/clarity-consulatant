import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:intl/intl.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import '../services/presence_service.dart';
import '../services/status_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import '../widgets/status_tray.dart';
import 'main_shell_screen.dart';

/// Consultant home ("Studio"): availability, real earnings and recent consultations.
class ConsultantDashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ConsultantDashboardScreen({super.key, this.onOpenDrawer});

  @override
  State<ConsultantDashboardScreen> createState() => _ConsultantDashboardScreenState();
}

class _ConsultantDashboardScreenState extends State<ConsultantDashboardScreen> {
  List<CallSessionModel> _recentCalls = [];
  Map<String, dynamic>? _balance;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final api = ApiService();
    final results = await Future.wait([api.getCallHistory(), api.getPayouts()]);
    ChatService().conversations();
    StatusService().loadStatuses();
    if (!mounted) return;
    setState(() {
      _recentCalls = results[0] as List<CallSessionModel>;
      _balance = (results[1] as Map<String, dynamic>?)?['balance'];
      _isLoading = false;
    });
  }

  Future<void> _toggle(bool value) async {
    final ok = await PresenceService().setOnline(value);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(!ok
          ? 'Could not update your status. Check your connection.'
          : value
              ? 'You are available. Clients can call you now.'
              : 'You are away. Clients can\'t call you.'),
      backgroundColor: ok ? null : AppConstants.callHangup,
    ));
  }

  /// Amount, or "—" when earnings could not be loaded (never a made-up ₹0).
  String _money(num? v) => v == null ? '—' : '${AppConstants.currencySymbol}${NumberFormat('#,##0.##').format(v)}';

  /// "Dr. Sarah Jenkins" -> "Dr. Sarah"; "Alex Rivera" -> "Alex".
  static String _greetingName(String? full) {
    final parts = (full ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'there';
    if (parts.length > 1 && parts.first.endsWith('.')) return '${parts[0]} ${parts[1]}';
    return parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = ApiService().currentUser;
    final firstName = _greetingName(user?.name);
    final secs = _balance?['seconds'] as num?;

    return Scaffold(
      appBar: AppBar(leading: drawerButton(widget.onOpenDrawer), title: const Text('Studio'), actions: const [NotificationBell()]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: [
            Text('Hello, $firstName', style: textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Manage your availability, messages and earnings.',
              style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Availability
            ValueListenableBuilder<bool>(
              valueListenable: PresenceService().isOnline,
              builder: (_, online, _) => Material(
                color: online ? AppConstants.primaryDark : AppConstants.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.lgAll,
                  side: online ? BorderSide.none : const BorderSide(color: AppConstants.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Icon(
                        online ? Icons.wifi_tethering_rounded : Icons.wifi_tethering_off_rounded,
                        color: online ? Colors.white : AppConstants.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              online ? 'You\'re available' : 'You\'re away',
                              style: textTheme.titleMedium?.copyWith(color: online ? Colors.white : null),
                            ),
                            Text(
                              online ? 'Incoming client calls will ring on this phone.' : 'Turn on to receive client calls.',
                              style: textTheme.bodySmall?.copyWith(color: online ? Colors.white70 : null),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: online,
                        onChanged: _toggle,
                        activeThumbColor: Colors.white,
                        activeTrackColor: AppConstants.primaryLight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // WhatsApp-style 24-hour Status updates
            Container(
              decoration: BoxDecoration(
                color: AppConstants.surface,
                borderRadius: AppRadius.lgAll,
                border: Border.all(color: AppConstants.border),
              ),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: StatusTray(
                onSeeAll: () => MainShellScreen.selectTab(context, ShellTab.status),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Stats
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Total earned',
                    value: _isLoading ? '—' : _money(_balance?['earned'] as num?),
                    onTap: () => MainShellScreen.selectTab(context, ShellTab.earnings),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _StatCard(
                    label: 'Available to withdraw',
                    value: _isLoading ? '—' : _money(_balance?['available'] as num?),
                    onTap: () => MainShellScreen.selectTab(context, ShellTab.earnings),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: _StatCard(label: 'Paid consultations', value: _isLoading ? '—' : '${_balance?['calls'] ?? '—'}')),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _StatCard(label: 'Minutes consulted', value: _isLoading || secs == null ? '—' : '${secs ~/ 60}')),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Messages shortcut
            ValueListenableBuilder<int>(
              valueListenable: ChatService().unreadCount,
              builder: (_, unread, _) => Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(Icons.chat_bubble_outline_rounded),
                  title: const Text('Messages'),
                  subtitle: Text(unread > 0 ? '$unread unread from clients' : 'No unread messages'),
                  trailing: unread > 0
                      ? Tag('$unread new')
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => MainShellScreen.selectTab(context, ShellTab.messages),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            SectionHeader(
              'Recent consultations',
              trailing: TextButton(
                onPressed: () => MainShellScreen.selectTab(context, ShellTab.history),
                child: const Text('See all'),
              ),
            ),
            if (_isLoading)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (_recentCalls.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: EmptyState(
                    icon: Icons.videocam_outlined,
                    title: 'No consultations yet',
                    message: 'Stay available to receive calls from clients.',
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < _recentCalls.take(5).length; i++) ...[
                      if (i > 0) const Divider(),
                      _CallTile(call: _recentCalls[i]),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _StatCard({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(label, style: textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallTile extends StatelessWidget {
  final CallSessionModel call;
  const _CallTile({required this.call});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mins = call.durationSeconds ~/ 60;
    final secs = call.durationSeconds % 60;
    final isVideo = call.callType == 'video';
    return ListTile(
      leading: AppAvatar(name: call.peerName ?? '?', url: call.peerAvatar, size: 40),
      title: Text(call.peerName ?? 'Client', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${isVideo ? 'Video' : 'Voice'} · ${call.durationSeconds > 0 ? '${mins}m ${secs}s' : _status(call.status)}',
        style: textTheme.bodySmall,
      ),
      trailing: call.totalCost > 0
          ? Text(
              '+${AppConstants.currencySymbol}${call.totalCost.toStringAsFixed(call.totalCost < 10 ? 2 : 0)}',
              style: textTheme.titleSmall?.copyWith(color: AppConstants.success),
            )
          : null,
    );
  }

  String _status(String s) => switch (s) {
        'missed' => 'Missed',
        'rejected' => 'Declined',
        'ended' => 'Completed',
        _ => s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}',
      };
}
