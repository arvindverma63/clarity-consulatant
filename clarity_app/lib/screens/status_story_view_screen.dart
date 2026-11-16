import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/status_model.dart';
import '../services/status_service.dart';
import 'consultant_detail_screen.dart';

class StatusStoryViewScreen extends StatefulWidget {
  final List<StatusItem> statuses;
  final int consultantId;
  final String consultantName;
  final String? consultantAvatar;
  final String? consultantTitle;
  final int initialIndex;
  final VoidCallback? onFinished;

  const StatusStoryViewScreen({
    super.key,
    required this.statuses,
    required this.consultantId,
    required this.consultantName,
    this.consultantAvatar,
    this.consultantTitle,
    this.initialIndex = 0,
    this.onFinished,
  });

  @override
  State<StatusStoryViewScreen> createState() => _StatusStoryViewScreenState();
}

class _StatusStoryViewScreenState extends State<StatusStoryViewScreen>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  late AnimationController _animController;
  bool _isPaused = false;
  final StatusService _statusService = StatusService();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.statuses.length - 1);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _nextStatus();
      }
    });

    _startCurrentStatus();
  }

  void _startCurrentStatus() {
    _animController.stop();
    _animController.reset();

    if (_currentIndex >= 0 && _currentIndex < widget.statuses.length) {
      final current = widget.statuses[_currentIndex];
      if (!current.hasViewed) {
        _statusService.markViewed(current.id);
      }
      _animController.forward();
    }
  }

  void _nextStatus() {
    if (_currentIndex < widget.statuses.length - 1) {
      setState(() {
        _currentIndex++;
      });
      _startCurrentStatus();
    } else {
      _animController.stop();
      if (widget.onFinished != null) {
        widget.onFinished!();
      }
      Navigator.of(context).pop();
    }
  }

  void _prevStatus() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
      _startCurrentStatus();
    } else {
      _animController.reset();
      _animController.forward();
    }
  }

  void _pause() {
    if (!_isPaused) {
      _isPaused = true;
      _animController.stop();
    }
  }

  void _resume() {
    if (_isPaused) {
      _isPaused = false;
      _animController.forward();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.statuses.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }

    final currentStatus = widget.statuses[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapDown: (_) => _pause(),
        onTapUp: (_) => _resume(),
        onTapCancel: () => _resume(),
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null && details.primaryVelocity! > 300) {
            Navigator.of(context).pop();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Status Content (Photo or Text)
            _buildStatusContent(currentStatus),

            // Tap navigation zones (Left 30% prev, Right 70% next)
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _prevStatus,
                  ),
                ),
                Expanded(
                  flex: 7,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _nextStatus,
                  ),
                ),
              ],
            ),

            // Top overlay: Progress bars + Consultant info
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.black87, Colors.transparent],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                padding: const EdgeInsets.only(top: 44, left: 12, right: 12, bottom: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Progress Indicators
                    Row(
                      children: List.generate(widget.statuses.length, (index) {
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: AnimatedBuilder(
                              animation: _animController,
                              builder: (context, child) {
                                double value = 0.0;
                                if (index < _currentIndex) {
                                  value = 1.0;
                                } else if (index == _currentIndex) {
                                  value = _animController.value;
                                }
                                return LinearProgressIndicator(
                                  value: value,
                                  backgroundColor: Colors.white.withValues(alpha: 0.35),
                                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                  minHeight: 2.5,
                                  borderRadius: BorderRadius.circular(2),
                                );
                              },
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),

                    // Header: Avatar, Name, Time, Close
                    Row(
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: (widget.consultantAvatar != null &&
                                    widget.consultantAvatar!.trim().isNotEmpty)
                                ? CachedNetworkImage(
                                    imageUrl: widget.consultantAvatar!.trim(),
                                    fit: BoxFit.cover,
                                    placeholder: (_, _) => Container(
                                      color: Colors.white24,
                                      alignment: Alignment.center,
                                      child: Text(
                                        widget.consultantName.isNotEmpty
                                            ? widget.consultantName[0].toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                            color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    errorWidget: (_, _, _) => Container(
                                      color: Colors.white24,
                                      alignment: Alignment.center,
                                      child: Text(
                                        widget.consultantName.isNotEmpty
                                            ? widget.consultantName[0].toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                            color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  )
                                : Container(
                                    color: Colors.white24,
                                    alignment: Alignment.center,
                                    child: Text(
                                      widget.consultantName.isNotEmpty
                                          ? widget.consultantName[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                          color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.consultantName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                currentStatus.timeAgo.isNotEmpty
                                    ? currentStatus.timeAgo
                                    : 'Today',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Action for Clients: Consult / View Profile
            Positioned(
              bottom: 24,
              left: 20,
              right: 20,
              child: Center(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF00A884),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  icon: const Icon(Icons.video_call_rounded, color: Colors.white, size: 20),
                  label: const Text(
                    'Book Consultation',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                  ),
                  onPressed: () {
                    _pause();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ConsultantDetailScreen(consultantId: widget.consultantId),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusContent(StatusItem status) {
    if (status.mediaType == 'image' && status.mediaUrl != null && status.mediaUrl!.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: status.mediaUrl!,
            fit: BoxFit.contain,
            placeholder: (_, _) => const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
            errorWidget: (_, _, _) => const Center(
              child: Icon(Icons.broken_image_rounded, size: 48, color: Colors.white54),
            ),
          ),
          if (status.caption.isNotEmpty)
            Positioned(
              bottom: 80,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status.caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
        ],
      );
    } else {
      // Text status with WhatsApp-like colorful background
      return Container(
        color: status.parsedBgColor,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        alignment: Alignment.center,
        child: Text(
          status.caption,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w600,
            height: 1.35,
            letterSpacing: 0.3,
          ),
        ),
      );
    }
  }
}
