import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/notification_bell.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'consultant_detail_screen.dart';
import 'call_history_screen.dart';
import 'video_call_screen.dart';
import 'wallet_screen.dart';
import '../services/status_service.dart';
import '../widgets/status_tray.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const HomeScreen({super.key, this.onOpenDrawer});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<UserModel> _consultants = [];
  bool _isLoading = true;
  int _availableMinutes = 0;
  double _walletBalance = 0.0;

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;
  String _selectedCategory = 'All';
  bool _onlineOnly = false;
  bool _topRatedOnly = false;
  String _sortBy = 'rating'; // 'rating', 'reviews'

  static const _categories = ['All', 'Technology', 'Healthcare', 'Legal', 'Finance', 'Career', 'Business'];

  static const _sortOptions = {
    'rating': 'Top rated',
    'reviews': 'Most reviewed',
  };

  @override
  void initState() {
    super.initState();
    _loadConsultants();
    _loadWalletPreview();
    StatusService().loadStatuses();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadWalletPreview() async {
    try {
      final wallet = await ApiService().getWalletDetails();
      if (wallet != null && mounted) {
        setState(() {
          _availableMinutes = (wallet['available_minutes'] as num?)?.toInt() ?? 0;
          _walletBalance = (wallet['wallet_balance_inr'] as num?)?.toDouble() ?? 0.0;
        });
      }
    } catch (_) {}
  }

  void _onSearchChanged(String query) {
    setState(() {}); // refresh clear button
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 320), _loadConsultants);
  }

  Future<void> _loadConsultants() async {
    setState(() => _isLoading = true);

    final results = await ApiService().getConsultants(
      category: _selectedCategory,
      search: _searchController.text.trim(),
      isOnline: _onlineOnly ? true : null,
      sort: _sortBy,
    );

    if (!mounted) return;
    var filtered = List<UserModel>.from(results);
    if (_topRatedOnly) filtered = filtered.where((c) => c.rating >= 4.8).toList();
    if (_onlineOnly) filtered = filtered.where((c) => c.isOnline).toList();

    setState(() {
      _consultants = filtered;
      _isLoading = false;
    });
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedCategory = 'All';
      _onlineOnly = false;
      _topRatedOnly = false;
      _sortBy = 'rating';
    });
    _loadConsultants();
  }

  bool get _hasActiveFilters =>
      _selectedCategory != 'All' ||
      _onlineOnly ||
      _topRatedOnly ||
      _sortBy != 'rating' ||
      _searchController.text.trim().isNotEmpty;

  Future<void> _openWallet() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
    _loadWalletPreview();
  }

  void _openProfile(UserModel c) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ConsultantDetailScreen(consultantId: c.id)),
    );
  }

  Future<void> _initiateQuickCall(UserModel consultant) async {
    if (_availableMinutes <= 0) {
      final buyMore = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Add minutes to call'),
          content: const Text(
            'You have no consultation minutes left. Add minutes to your wallet to start a video session.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add minutes')),
          ],
        ),
      );
      if (buyMore == true && mounted) await _openWallet();
      return;
    }

    final session = await ApiService().initiateCall(receiverId: consultant.id, callType: 'video');
    if (!mounted) return;

    if (session != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: session.roomId,
            receiverId: consultant.id,
            peerName: consultant.name,
            peerAvatar: consultant.avatar,
            isCaller: true,
            callType: 'video',
          ),
        ),
      );
      _loadWalletPreview();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not start the call. Check your connection and try again.'),
          backgroundColor: AppConstants.callHangup,
        ),
      );
    }
  }

  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Sort by', style: Theme.of(ctx).textTheme.titleLarge),
            ),
            for (final entry in _sortOptions.entries)
              ListTile(
                title: Text(entry.value),
                trailing: _sortBy == entry.key
                    ? const Icon(Icons.check_rounded, color: AppConstants.primary)
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _sortBy = entry.key);
                  _loadConsultants();
                },
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;
    final textTheme = Theme.of(context).textTheme;
    final firstName = (user?.name.trim().isNotEmpty ?? false) ? user!.name.trim().split(' ').first : 'there';

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(icon: const Icon(Icons.menu_rounded), tooltip: 'Menu', onPressed: widget.onOpenDrawer)
            : null,
        title: const Text('Find an expert'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'Call history',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CallHistoryScreen()),
            ),
          ),
          const NotificationBell(),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([_loadConsultants(), _loadWalletPreview()]),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.gutter, AppSpacing.gutter, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Hello, $firstName', style: textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      'Talk to verified consultants over secure video.',
                      style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _WalletSummary(
                      minutes: _availableMinutes,
                      balance: _walletBalance,
                      onTap: _openWallet,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const StatusTray(),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search by name or expertise',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 20),
                                onPressed: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                },
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Categories
            SliverToBoxAdapter(
              child: SizedBox(
                height: 56,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 0),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, i) {
                    final name = _categories[i];
                    return ChoiceChip(
                      label: Text(name),
                      selected: name == _selectedCategory,
                      onSelected: (_) {
                        setState(() => _selectedCategory = name);
                        _loadConsultants();
                      },
                    );
                  },
                ),
              ),
            ),

            // Filters + sort
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
                child: Row(
                  children: [
                    FilterChip(
                      avatar: Icon(Icons.circle,
                          size: 10, color: _onlineOnly ? AppConstants.callOnline : AppConstants.textMuted),
                      label: const Text('Online now'),
                      selected: _onlineOnly,
                      onSelected: (v) {
                        setState(() => _onlineOnly = v);
                        _loadConsultants();
                      },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FilterChip(
                      label: const Text('4.8+ rating'),
                      selected: _topRatedOnly,
                      onSelected: (v) {
                        setState(() => _topRatedOnly = v);
                        _loadConsultants();
                      },
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _showSortSheet,
                      icon: const Icon(Icons.swap_vert_rounded, size: 18),
                      label: Text(_sortOptions[_sortBy]!.split(':').first),
                      style: TextButton.styleFrom(foregroundColor: AppConstants.textPrimary),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isLoading
                            ? 'Loading…'
                            : '${_consultants.length} ${_consultants.length == 1 ? 'expert' : 'experts'}',
                        style: textTheme.titleSmall?.copyWith(color: AppConstants.textSecondary),
                      ),
                    ),
                    if (_hasActiveFilters)
                      TextButton(onPressed: _resetFilters, child: const Text('Clear filters')),
                  ],
                ),
              ),
            ),

            if (_isLoading)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_consultants.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(hasFilters: _hasActiveFilters, onReset: _resetFilters),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xl),
                sliver: SliverList.separated(
                  itemCount: _consultants.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, i) {
                    final c = _consultants[i];
                    return _ConsultantCard(
                      consultant: c,
                      onTap: () => _openProfile(c),
                      onCall: () => _initiateQuickCall(c),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WalletSummary extends StatelessWidget {
  final int minutes;
  final double balance;
  final VoidCallback onTap;

  const _WalletSummary({required this.minutes, required this.balance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppConstants.primaryDark,
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        borderRadius: AppRadius.lgAll,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Available minutes', style: textTheme.bodySmall?.copyWith(color: Colors.white70)),
                    const SizedBox(height: 4),
                    Text(
                      '$minutes min',
                      style: textTheme.headlineSmall?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Wallet balance ${AppConstants.currencySymbol}${balance.toStringAsFixed(0)}',
                      style: textTheme.bodySmall?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppConstants.primaryDark,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const Text('Add minutes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsultantCard extends StatelessWidget {
  final UserModel consultant;
  final VoidCallback onTap;
  final VoidCallback onCall;

  const _ConsultantCard({required this.consultant, required this.onTap, required this.onCall});

  @override
  Widget build(BuildContext context) {
    final c = consultant;
    final textTheme = Theme.of(context).textTheme;
    final bio = c.bio?.trim() ?? '';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(name: c.name, url: c.avatar, online: c.isOnline),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded, size: 16, color: AppConstants.primary),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          c.title?.isNotEmpty == true ? c.title! : 'Consultant',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 16, color: AppConstants.accent),
                            const SizedBox(width: 2),
                            Text(c.rating.toStringAsFixed(1), style: textTheme.labelLarge),
                            Text(' (${c.reviewsCount})', style: textTheme.bodySmall),
                            if (c.category?.isNotEmpty == true) ...[
                              Text('  ·  ', style: textTheme.bodySmall),
                              Flexible(
                                child: Text(
                                  c.category!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary, height: 1.4),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              const Divider(),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.isOnline ? AppConstants.success : AppConstants.textMuted,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              c.isOnline ? 'Available now' : 'Currently away',
                              style: textTheme.bodyMedium?.copyWith(
                                color: c.isOnline ? AppConstants.success : AppConstants.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        if (c.category?.isNotEmpty == true) ...[
                          const SizedBox(height: 2),
                          Text(
                            c.category!,
                            style: textTheme.bodySmall?.copyWith(color: AppConstants.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: onCall,
                    icon: const Icon(Icons.videocam_rounded, size: 18),
                    label: const Text('Call'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final String? url;
  final bool online;

  const _Avatar({required this.name, required this.url, required this.online});

  @override
  Widget build(BuildContext context) {
    final initial = Container(
      color: AppConstants.primarySoft,
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppConstants.primaryDark),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipOval(
          child: SizedBox(
            width: 56,
            height: 56,
            child: url != null && url!.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: url!,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(color: AppConstants.divider),
                    errorWidget: (_, _, _) => initial,
                  )
                : initial,
          ),
        ),
        if (online)
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: AppConstants.callOnline,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool hasFilters;
  final VoidCallback onReset;

  const _EmptyState({required this.hasFilters, required this.onReset});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.person_search_outlined, size: 48, color: AppConstants.textMuted),
          const SizedBox(height: AppSpacing.lg),
          Text('No experts found', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            hasFilters ? 'Try a different search or clear your filters.' : 'No consultants are available right now.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary),
          ),
          if (hasFilters) ...[
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(onPressed: onReset, child: const Text('Clear filters')),
          ],
        ],
      ),
    );
  }
}
