import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/call_sound_service.dart';
import '../services/call_notification_service.dart';
import '../services/firebase_signaling_service.dart';
import 'video_call_screen.dart';

class IncomingCallScreen extends StatefulWidget {
  final CallSessionModel callSession;

  const IncomingCallScreen({super.key, required this.callSession});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    // Play authentic WhatsApp call ringtone on continuous loop
    CallSoundService().playIncomingRingtone();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    CallNotificationService().cancelCallNotification();
    CallSoundService().stopAllSounds();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _acceptCall() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    // Stop ringtone immediately
    await CallSoundService().stopAllSounds();

    final ok = await ApiService().respondCall(
      roomId: widget.callSession.roomId,
      action: 'accept',
    );

    if (FirebaseSignalingService().isInitialized) {
      await FirebaseSignalingService().answerRoom(
        roomId: widget.callSession.roomId,
        answer: RTCSessionDescription('', 'answer'),
      );
    }

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: widget.callSession.roomId,
            receiverId: widget.callSession.callerId,
            peerName: widget.callSession.peerName ?? 'Consultant',
            peerAvatar: widget.callSession.peerAvatar,
            isCaller: false,
            callType: widget.callSession.callType,
          ),
        ),
      );
    } else {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to connect to consultation call')),
      );
    }
  }

  Future<void> _declineCall() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    // Stop ringtone immediately
    await CallSoundService().stopAllSounds();

    await Future.wait([
      ApiService().respondCall(
        roomId: widget.callSession.roomId,
        action: 'reject',
      ),
      if (FirebaseSignalingService().isInitialized)
        FirebaseSignalingService().rejectRoom(widget.callSession.roomId),
    ]);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final callerName = widget.callSession.peerName ?? 'Consultant';
    final callerTitle = widget.callSession.peerTitle ?? 'Expert Consultation';
    final isVideo = widget.callSession.callType == 'video';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B141A), // WhatsApp Deep Dark Background
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.2),
              radius: 1.2,
              colors: [
                Color(0xFF17292F),
                Color(0xFF0B141A),
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 24),

                // Top WhatsApp Security Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_rounded, size: 13, color: Color(0xFF25D366)),
                      SizedBox(width: 6),
                      Text(
                        'End-to-end encrypted',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Call Type Pill
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                      size: 16,
                      color: const Color(0xFF25D366),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isVideo ? 'WhatsApp Video Call' : 'WhatsApp Voice Call',
                      style: const TextStyle(
                        color: Color(0xFF25D366),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 36),

                // Multi-Ring Animated Radar Pulse around Avatar
                AnimatedBuilder(
                  animation: _animController,
                  builder: (context, child) {
                    final pulse = _animController.value;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer Ring
                        Container(
                          width: 170 + (pulse * 60),
                          height: 170 + (pulse * 60),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF25D366).withValues(alpha: (1.0 - pulse) * 0.4),
                              width: 1.5,
                            ),
                          ),
                        ),
                        // Middle Ring
                        Container(
                          width: 140 + (pulse * 30),
                          height: 140 + (pulse * 30),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF25D366).withValues(alpha: (1.0 - pulse) * 0.6),
                              width: 2.0,
                            ),
                          ),
                        ),
                        // Inner Photo Frame
                        Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFF25D366), width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF25D366).withValues(alpha: 0.35),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(65),
                            child: widget.callSession.peerAvatar != null &&
                                    widget.callSession.peerAvatar!.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: widget.callSession.peerAvatar!,
                                    fit: BoxFit.cover,
                                    errorWidget: (context, url, error) => _buildFallbackAvatar(callerName),
                                  )
                                : _buildFallbackAvatar(callerName),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 28),

                // Caller Name
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    callerName,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // Caller Professional Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    callerTitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Ringing Status with Pulsing Green Dot
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF25D366).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.ring_volume_rounded, size: 14, color: Color(0xFF25D366)),
                      SizedBox(width: 6),
                      Text(
                        'Ringing...',
                        style: TextStyle(
                          color: Color(0xFF25D366),
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Bottom WhatsApp Calling Actions (Decline & Accept)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Decline Column
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: _isProcessing ? null : _declineCall,
                            child: Container(
                              width: 66,
                              height: 66,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEA4335),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x66EA4335),
                                    blurRadius: 16,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.call_end_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Decline',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      // Accept Column
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: _isProcessing ? null : _acceptCall,
                            child: Container(
                              width: 66,
                              height: 66,
                              decoration: const BoxDecoration(
                                color: Color(0xFF25D366),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x8825D366),
                                    blurRadius: 18,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Accept',
                            style: TextStyle(
                              color: Color(0xFF25D366),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackAvatar(String name) {
    return Container(
      color: const Color(0xFF128C7E),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'C',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 48,
          ),
        ),
      ),
    );
  }
}
