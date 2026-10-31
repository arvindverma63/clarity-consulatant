import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import 'consultant_detail_screen.dart';
import 'call_history_screen.dart';
import 'incoming_call_screen.dart';
import 'video_call_screen.dart';
import 'login_screen.dart';
import 'api_docs_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<UserModel> _consultants = [];
  bool _isLoading = true;
  String _selectedCategory = 'All';
  final TextEditingController _searchController = TextEditingController();
  Timer? _incomingCallTimer;

  final List<String> _categories = [
    'All',
    'Technology',
    'Healthcare',
    'Legal',
    'Finance',
    'Career',
    'Business',
  ];

  @override
  void initState() {
    super.initState();
    _loadConsultants();
    _startIncomingCallListener();
  }

  @override
  void dispose() {
    _incomingCallTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _startIncomingCallListener() {
    // Poll every 3 seconds for incoming calls
    _incomingCallTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      final incoming = await ApiService().checkIncomingCall();
      if (incoming != null && mounted) {
        timer.cancel(); // Stop polling while call is handling
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => IncomingCallScreen(callSession: incoming),
          ),
        );
        if (mounted) _startIncomingCallListener(); // Resume polling after call completes
      }
    });
  }

  Future<void> _loadConsultants() async {
    setState(() => _isLoading = true);
    final results = await ApiService().getConsultants(
      category: _selectedCategory,
      search: _searchController.text.trim(),
    );
    if (mounted) {
      setState(() {
        _consultants = results;
        _isLoading = false;
      });
    }
  }

  Future<void> _initiateQuickCall(UserModel consultant) async {
    final session = await ApiService().initiateCall(
      receiverId: consultant.id,
      callType: 'video',
    );

    if (!mounted) return;

    if (session != null) {
      _incomingCallTimer?.cancel();
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: session.roomId,
            receiverId: consultant.id,
            peerName: consultant.name,
            peerAvatar: consultant.avatar,
            isCaller: true,
          ),
        ),
      );
      if (mounted) _startIncomingCallListener();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to initiate call. Check server/database connection.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppConstants.primaryColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.videocam, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Text(
              'Clarity',
              style: TextStyle(
                color: AppConstants.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book_rounded, color: AppConstants.textPrimary),
            tooltip: 'API Documentation & Swagger',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ApiDocsScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.history_rounded, color: AppConstants.textPrimary),
            tooltip: 'Call History',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CallHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppConstants.textSecondary),
            tooltip: 'Sign Out',
            onPressed: () async {
              await ApiService().logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadConsultants,
        child: Column(
          children: [
            // User Greeting Header
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppConstants.primaryColor.withOpacity(0.1),
                    backgroundImage: user?.avatar != null ? NetworkImage(user!.avatar!) : null,
                    child: user?.avatar == null
                        ? Text(user?.name.isNotEmpty == true ? user!.name[0] : 'U')
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, ${user?.name ?? 'Client'}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                        const Text(
                          'Find and consult top experts instantly',
                          style: TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                onSubmitted: (_) => _loadConsultants(),
                decoration: InputDecoration(
                  hintText: 'Search by name, expertise, keyword...',
                  prefixIcon: const Icon(Icons.search, color: AppConstants.textSecondary),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _loadConsultants();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
              ),
            ),

            // Categories list
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final cat = _categories[idx];
                  final isSelected = cat == _selectedCategory;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: isSelected,
                    selectedColor: AppConstants.primaryColor,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppConstants.textPrimary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                    onSelected: (val) {
                      setState(() => _selectedCategory = cat);
                      _loadConsultants();
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            // Consultants List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _consultants.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.person_search, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text(
                                'No consultants found',
                                style: TextStyle(color: AppConstants.textSecondary, fontSize: 16),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: _loadConsultants,
                                child: const Text('Refresh'),
                              )
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _consultants.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final c = _consultants[index];
                            return _buildConsultantCard(c);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsultantCard(UserModel c) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ConsultantDetailScreen(consultantId: c.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Avatar with Online dot
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: c.avatar != null
                            ? CachedNetworkImage(
                                imageUrl: c.avatar!,
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => Container(
                                  width: 64,
                                  height: 64,
                                  color: AppConstants.primaryColor.withOpacity(0.1),
                                  child: const Icon(Icons.person, color: AppConstants.primaryColor),
                                ),
                              )
                            : Container(
                                width: 64,
                                height: 64,
                                color: AppConstants.primaryColor.withOpacity(0.1),
                                child: const Icon(Icons.person, color: AppConstants.primaryColor),
                              ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: c.isOnline ? const Color(0xFF10B981) : Colors.grey,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),

                  // Consultant Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.star, size: 14, color: Colors.amber),
                                  const SizedBox(width: 2),
                                  Text(
                                    c.rating.toStringAsFixed(1),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: Colors.amber,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.title ?? 'Consultant',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (c.category != null && c.category!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppConstants.primaryColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              c.category!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppConstants.primaryColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 10),

              // Bottom rate & action buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        '\$${c.hourlyRate.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.primaryDark,
                        ),
                      ),
                      const Text(
                        '/hr',
                        style: TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _initiateQuickCall(c),
                    icon: const Icon(Icons.videocam_rounded, size: 18),
                    label: const Text('Start Call'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
