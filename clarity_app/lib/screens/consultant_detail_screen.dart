import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';
import '../services/api_service.dart';
import 'video_call_screen.dart';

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

    final session = await ApiService().initiateCall(
      receiverId: widget.consultantId,
      callType: callType,
    );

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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(child: Text('Failed to initiate consultation. Check server.')),
            ],
          ),
          backgroundColor: Colors.redAccent.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppConstants.primary)),
      );
    }

    if (_data == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Consultant Profile')),
        body: const Center(child: Text('Consultant details could not be loaded')),
      );
    }

    final name = _data!['name'] ?? '';
    final title = _data!['title'] ?? 'Professional Advisor';
    final category = _data!['category'] ?? 'General';
    final bio = _data!['bio'] ?? 'Experienced consultant providing strategic advice, mentorship, and high-impact guidance.';
    final hourlyRate = double.tryParse(_data!['hourly_rate']?.toString() ?? '50') ?? 50.0;
    final rating = double.tryParse(_data!['rating']?.toString() ?? '5.0') ?? 5.0;
    final reviewsCount = int.tryParse(_data!['reviews_count']?.toString() ?? '0') ?? 0;
    final avatar = _data!['avatar'];
    final reviews = (_data!['reviews'] as List?) ?? [];

    return Scaffold(
      backgroundColor: AppConstants.background,
      body: CustomScrollView(
        slivers: [
          // Collapsible Image Header
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  avatar != null
                      ? CachedNetworkImage(
                          imageUrl: avatar,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => Container(color: AppConstants.primaryDark),
                        )
                      : Container(color: AppConstants.primaryDark),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Details Body
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Headline & Availability
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppConstants.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          category,
                          style: const TextStyle(
                            color: AppConstants.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.circle, color: Color(0xFF10B981), size: 10),
                      const SizedBox(width: 4),
                      const Text(
                        'Available Now',
                        style: TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Metrics Cards
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetricColumn('Rating', rating.toStringAsFixed(1), Icons.star_rounded, Colors.amber),
                        _buildDivider(),
                        _buildMetricColumn('Reviews', reviewsCount.toString(), Icons.reviews_outlined, AppConstants.primary),
                        _buildDivider(),
                        _buildMetricColumn('Hourly Rate', '₹${hourlyRate.toStringAsFixed(0)}/hr', Icons.currency_rupee_rounded, Colors.green),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Bio Section
                  const Text(
                    'About Advisor',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      bio,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Client Reviews
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Verified Client Reviews',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      Text(
                        '${reviews.length} total',
                        style: const TextStyle(color: AppConstants.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (reviews.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'No reviews submitted yet. You can be the first to consult with this advisor!',
                        style: TextStyle(color: AppConstants.textSecondary, fontStyle: FontStyle.italic),
                      ),
                    )
                  else
                    ...reviews.map((r) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundImage: r['client_avatar'] != null
                                        ? NetworkImage(r['client_avatar'])
                                        : null,
                                    child: r['client_avatar'] == null
                                        ? const Icon(Icons.person, size: 16)
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    r['client_name'] ?? 'Client',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const Spacer(),
                                  Row(
                                    children: List.generate(
                                      5,
                                      (idx) => Icon(
                                        Icons.star_rounded,
                                        size: 16,
                                        color: idx < (r['rating'] ?? 5) ? Colors.amber : Colors.grey.shade300,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (r['comment'] != null && r['comment'].toString().isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  r['comment'],
                                  style: const TextStyle(color: AppConstants.textSecondary, fontSize: 13),
                                ),
                              ],
                            ],
                          ),
                        )),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),

      // Fixed Bottom Actions
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _startCall('audio'),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text('Audio Call'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppConstants.primary,
                    side: const BorderSide(color: AppConstants.primary),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () => _startCall('video'),
                  icon: const Icon(Icons.videocam_rounded, size: 20),
                  label: const Text('Start Video Consultation'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricColumn(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppConstants.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      height: 36,
      width: 1,
      color: Colors.grey.shade200,
    );
  }
}
