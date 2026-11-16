import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/status_model.dart';
import '../services/status_service.dart';
import '../constants.dart';
import '../widgets/ui.dart';

class StatusStoryViewScreen extends StatefulWidget {
  final List<StatusItem> statuses;
  final String consultantName;
  final String? consultantAvatar;
  final String? consultantTitle;
  final int initialIndex;
  final VoidCallback? onFinished;

  const StatusStoryViewScreen({
    super.key,
    required this.statuses,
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
      // Mark as viewed if not mine
      if (!current.isMine && !current.hasViewed) {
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

  Future<void> _showViewersSheet(StatusItem item) async {
    _pause();
    final viewers = await _statusService.getStatusViewers(item.id);

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.remove_red_eye_rounded, size: 20, color: Color(0xFF00A884)),
                          const SizedBox(width: 8),
                          Text(
                            'Viewed by ${viewers.length}',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AppConstants.callHangup),
                        tooltip: 'Delete status',
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: ctx,
                            builder: (dCtx) => AlertDialog(
                              title: const Text('Delete this status?'),
                              content: const Text('It will be removed immediately for all clients and viewers.'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('Cancel')),
                                FilledButton(
                                  style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
                                  onPressed: () => Navigator.pop(dCtx, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _statusService.deleteStatus(item.id);
                            if (mounted) {
                              Navigator.pop(context); // close story viewer
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(),
                if (viewers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30, horizontal: 20),
                    child: Center(
                      child: Text(
                        'No views yet. When clients or colleagues view your status, they will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppConstants.textSecondary),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: viewers.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, indent: 68),
                      itemBuilder: (ctx, i) {
                        final v = viewers[i];
                        return ListTile(
                          leading: AppAvatar(name: v.name, url: v.avatar, size: 40),
                          title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          subtitle: Text(
                            v.title?.isNotEmpty == true ? v.title! : (v.role == 'client' ? 'Client' : 'Consultant'),
                            style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                          ),
                          trailing: Text(
                            v.timeAgo,
                            style: const TextStyle(fontSize: 12, color: AppConstants.textMuted),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    _resume();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.statuses.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }

    final currentStatus = widget.statuses[_currentIndex];
    final isMine = currentStatus.isMine;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapDown: (_) => _pause(),
        onTapUp: (_) => _resume(),
        onTapCancel: () => _resume(),
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null && details.primaryVelocity! > 300) {
            Navigator.of(context).pop();
          } else if (details.primaryVelocity != null && details.primaryVelocity! < -300 && isMine) {
            _showViewersSheet(currentStatus);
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

            // Bottom Bar for Consultant: View Count & Audience details
            if (isMine)
              Positioned(
                bottom: 24,
                left: 0,
                right: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: () => _showViewersSheet(currentStatus),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white24, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.remove_red_eye_rounded, size: 16, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            '${currentStatus.viewsCount} views',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.keyboard_arrow_up_rounded, size: 18, color: Colors.white70),
                        ],
                      ),
                    ),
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
              bottom: status.isMine ? 70 : 30,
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
